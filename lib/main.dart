import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'core/constants/api_constants.dart';
import 'core/network/api_interceptor.dart';
import 'core/routes/app_route_generator.dart';
import 'core/services/app_info.dart';
import 'core/services/firebase_service.dart';
import 'core/services/force_update_service.dart';
import 'core/storage/secure_storage_service.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/update_gate.dart';
import 'features/auth/di/auth_injection.dart';
import 'features/auth/presentation/cubit/auth_cubit.dart';
import 'features/auth/presentation/cubit/auth_state.dart';
import 'features/gift_orders/services/gift_link_service.dart';
import 'core/navigation/login_gate.dart';
import 'core/services/install_referrer_service.dart';
import 'core/widgets/welcome_offer.dart';
import 'features/notifications/presentation/cubit/notifications_cubit.dart';
import 'features/notifications/services/firebase_messaging_service.dart';
import 'features/payments/di/payments_injection.dart' as payments_di;

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  await firebaseBackgroundMessageHandler(message);
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await FirebaseService.instance.initialize();
    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  } catch (_) {}

  await Hive.initFlutter();

  // Needs Firebase; when its init failed above the app must still start.
  try {
    await FirebaseMessagingService().initialize();
  } catch (_) {}

  await EasyLocalization.ensureInitialized();
  await init();
  payments_di.initPayments();

  // Cache app version/platform for the app-version request headers.
  await AppInfo.init();

  // Check Firebase Remote Config for a mandatory update (non-blocking).
  ForceUpdateService.instance.initialize();

  ApiConstants.printEndpoints();
  _initDeepLinks();
  InstallReferrerService.saveCampaignCode();

  runApp(
    EasyLocalization(
      supportedLocales: const [Locale('ar'), Locale('en')],
      path: 'assets/translations',
      fallbackLocale: const Locale('ar'),
      startLocale: const Locale('ar'),
      child: const MyApp(),
    ),
  );
}

void _initDeepLinks() {
  final appLinks = AppLinks();

  appLinks
      .getInitialLink()
      .then((Uri? uri) {
        if (uri != null) {
          _handleDeepLink(uri);
        }
      })
      .catchError((_) {});

  appLinks.uriLinkStream.listen(
    (Uri? uri) {
      if (uri != null) {
        _handleDeepLink(uri);
      }
    },
    onError: (_) {},
    cancelOnError: false,
  );
}

Uri? _lastDeepLink;
DateTime? _lastDeepLinkAt;

void _handleDeepLink(Uri uri) {
  // app_links can report the launch link through both getInitialLink() and
  // uriLinkStream; handling it twice pushed the same page twice.
  final now = DateTime.now();
  if (uri == _lastDeepLink &&
      _lastDeepLinkAt != null &&
      now.difference(_lastDeepLinkAt!) < const Duration(seconds: 5)) {
    return;
  }
  _lastDeepLink = uri;
  _lastDeepLinkAt = now;

  try {
    final campaignCode = _extractCampaignCode(uri);
    if (campaignCode != null) {
      GetIt.instance<SecureStorageService>()
          .savePendingCampaignCode(campaignCode)
          .catchError((_) {});
      _showSnack('campaign_code_saved'.tr(args: [campaignCode]));
      return;
    }

    final giftToken = GetIt.instance<GiftLinkService>().extractClaimToken(uri);
    if (giftToken != null && giftToken.isNotEmpty) {
      _navigateToGiftClaim(giftToken);
      return;
    }

    final isValidScheme = uri.scheme == 'loopmsq' || uri.scheme == 'intent';
    if (!isValidScheme) return;

    if (uri.scheme == 'intent') {
      final paymentId =
          uri.queryParameters['paymentId'] ?? uri.queryParameters['id'];
      if (paymentId != null && paymentId.isNotEmpty) {
        _navigateToPaymentSuccess(paymentId);
      }
      return;
    }

    final path = uri.path;
    final host = uri.host;
    if (host == 'payment' && (path == '/success' || path.contains('success'))) {
      final paymentId =
          uri.queryParameters['paymentId'] ?? uri.queryParameters['id'];
      if (paymentId != null && paymentId.isNotEmpty) {
        _navigateToPaymentSuccess(paymentId);
      }
    }
  } catch (_) {}
}

/// https://kinetic-app-sa.org/c/<code> from a WhatsApp campaign button.
String? _extractCampaignCode(Uri uri) {
  if (!uri.scheme.startsWith('http')) return null;
  final seg = uri.pathSegments;
  if (seg.length != 2 || seg.first != 'c') return null;
  final code = seg[1].trim();
  return RegExp(r'^[A-Za-z0-9_-]{1,50}$').hasMatch(code) ? code : null;
}

void _showSnack(String text) {
  void show() {
    final context = navigatorKey.currentContext;
    if (context == null) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  // A cold start opens the link before the first screen exists.
  WidgetsBinding.instance.addPostFrameCallback(
    (_) => Future.delayed(const Duration(milliseconds: 800), show),
  );
}

void _navigateToPaymentSuccess(String paymentId) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final context = navigatorKey.currentContext;
    if (context != null) {
      Navigator.of(context).pushNamed(
        AppRoutes.paymentSuccess,
        arguments: {'paymentId': paymentId},
      );
      return;
    }

    Future.delayed(const Duration(milliseconds: 500), () {
      final retryContext = navigatorKey.currentContext;
      if (retryContext != null) {
        Navigator.of(retryContext).pushNamed(
          AppRoutes.paymentSuccess,
          arguments: {'paymentId': paymentId},
        );
      }
    });
  });
}

void _navigateToGiftClaim(String token) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    final context = navigatorKey.currentContext;
    if (context != null) {
      Navigator.of(
        context,
      ).pushNamed(AppRoutes.giftClaimPreview, arguments: {'token': token});
      return;
    }

    Future.delayed(const Duration(milliseconds: 500), () {
      final retryContext = navigatorKey.currentContext;
      if (retryContext != null) {
        Navigator.of(
          retryContext,
        ).pushNamed(AppRoutes.giftClaimPreview, arguments: {'token': token});
      }
    });
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) {
            final authCubit = sl<AuthCubit>()..checkAuthStatus();
            ApiInterceptor.onSessionExpired = () {
              final state = authCubit.state;
              if (authCubit.isClosed ||
                  state is Guest ||
                  state is Unauthenticated ||
                  state is AuthInitial) {
                return;
              }
              authCubit.sessionExpired();
              navigatorKey.currentState?.pushNamedAndRemoveUntil(
                AppRoutes.welcome,
                (_) => false,
              );
            };
            return authCubit;
          },
        ),
        BlocProvider(
          create: (context) {
            final cubit = sl<NotificationsCubit>()..loadNotifications();
            // The cubit is a factory: refresh this app-wide instance, the one
            // the list and the home badge read, not a new throwaway one.
            FirebaseMessagingService.onForegroundMessage = () {
              if (!cubit.isClosed) cubit.refresh();
            };
            return cubit;
          },
        ),
      ],
      child: BlocListener<AuthCubit, AuthState>(
        listenWhen: (_, current) => current is Authenticated,
        listener: (context, state) async {
          // Loaded at startup before login (401), so the badge stayed at 0.
          context.read<NotificationsCubit>().refresh();
          // Offers fetched as a guest assume a new customer; ask again as this user.
          ApplicableCoupons.clearCache();

          // A guest signed in to finish an action: back to that page.
          final nav = navigatorKey.currentState;
          if (nav != null && LoginGate.resumeAfterLogin(nav)) return;

          final giftLinkService = GetIt.instance<GiftLinkService>();
          final pendingToken = await giftLinkService.getPendingClaimToken();
          if (pendingToken == null || pendingToken.isEmpty) return;
          // This listener sits above MaterialApp, so its context has no
          // Navigator; push through the app's navigator key instead.
          final navigator = navigatorKey.currentState;
          if (navigator == null) return;
          await giftLinkService.clearPendingClaimToken();

          navigator.pushNamed(
            AppRoutes.giftClaimPreview,
            arguments: {'token': pendingToken},
          );
        },
        child: MaterialApp(
          navigatorKey: navigatorKey,
          title: 'User App',
          debugShowCheckedModeBanner: false,
          localizationsDelegates: context.localizationDelegates,
          supportedLocales: context.supportedLocales,
          locale: context.locale,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.light,
          initialRoute: AppRoutes.splash,
          onGenerateRoute: AppRouteGenerator.generateRoute,
          builder: (context, child) =>
              UpdateGate(child: child ?? const SizedBox.shrink()),
        ),
      ),
    );
  }
}

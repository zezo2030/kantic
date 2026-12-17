import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:user_app/core/navigation/login_gate.dart';
import 'package:user_app/features/auth/domain/entities/user_entity.dart';
import 'package:user_app/features/auth/presentation/cubit/auth_cubit.dart';
import 'package:user_app/features/auth/presentation/cubit/auth_state.dart';

class _FakeAuthCubit extends Cubit<AuthState> implements AuthCubit {
  _FakeAuthCubit() : super(Guest());
  void signIn() => emit(
    Authenticated(
      user: UserEntity(
        id: 'u1',
        email: '',
        name: 'U',
        roles: const ['user'],
        language: 'ar',
        createdAt: DateTime(2026),
      ),
    ),
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Mimics a checkout page: a choice in local state, then "pay".
class _Checkout extends StatefulWidget {
  const _Checkout();
  @override
  State<_Checkout> createState() => _CheckoutState();
}

class _CheckoutState extends State<_Checkout> {
  int qty = 1;
  int paidWith = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Text('qty $qty'),
        TextButton(
          onPressed: () => setState(() => qty = 3),
          child: const Text('more'),
        ),
        TextButton(
          onPressed: () => LoginGate.requireLogin(
            context,
            () => setState(() => paidWith = qty),
          ),
          child: const Text('pay'),
        ),
        Text('paid $paidWith'),
      ],
    ),
  );
}

void main() {
  late _FakeAuthCubit auth;
  final navKey = GlobalKey<NavigatorState>();

  Widget app() => BlocProvider<AuthCubit>.value(
    value: auth,
    child: BlocListener<AuthCubit, AuthState>(
      listenWhen: (_, s) => s is Authenticated,
      listener: (_, _) => LoginGate.resumeAfterLogin(navKey.currentState!),
      child: MaterialApp(
        navigatorKey: navKey,
        routes: {
          '/': (_) => const _Checkout(),
          '/main': (_) => const Scaffold(body: Text('MAIN')),
          '/login': (ctx) => Scaffold(
            body: TextButton(
              onPressed: () {
                auth.signIn();
                LoginGate.goHomeAfterLogin(ctx);
              },
              child: const Text('sign in'),
            ),
          ),
        },
      ),
    ),
  );

  setUp(() => auth = _FakeAuthCubit());

  testWidgets('guest signs in and pays on the same page with the same choice', (
    tester,
  ) async {
    await tester.pumpWidget(app());
    await tester.tap(find.text('more'));
    await tester.tap(find.text('pay'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('paid 0'), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('sign in'));
    await tester.pumpAndSettle();

    expect(find.text('MAIN'), findsNothing);
    expect(find.text('qty 3'), findsOneWidget);
    expect(find.text('paid 3'), findsOneWidget);
    expect(LoginGate.isPending, isFalse);
  });

  testWidgets('backing out of login drops the action', (tester) async {
    await tester.pumpWidget(app());
    await tester.tap(find.text('pay'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(LoginGate.isPending, isTrue);

    navKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(LoginGate.isPending, isFalse);
    expect(find.text('paid 0'), findsOneWidget);
  });

  testWidgets('signed-in user pays straight away', (tester) async {
    auth.signIn();
    await tester.pumpWidget(app());
    await tester.tap(find.text('pay'));
    await tester.pump();
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('paid 1'), findsOneWidget);
  });
}

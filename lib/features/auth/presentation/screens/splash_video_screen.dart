import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/routes/app_route_generator.dart';
import '../cubit/auth_cubit.dart';
import '../cubit/auth_state.dart';
import 'welcome_screen.dart';

const _videoAsset = 'assets/videos/login.mp4';

/// Longer than the 4s clip, so a player that stalls can't trap the user here.
const _maxDuration = Duration(seconds: 8);

/// Plays the intro video once on launch, then moves on to the welcome screen.
class SplashVideoScreen extends StatefulWidget {
  const SplashVideoScreen({super.key});

  @override
  State<SplashVideoScreen> createState() => _SplashVideoScreenState();
}

class _SplashVideoScreenState extends State<SplashVideoScreen> {
  final _controller = VideoPlayerController.asset(
    _videoAsset,
    videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
  );
  Timer? _timeout;
  bool _finished = false;
  bool _precached = false;

  @override
  void initState() {
    super.initState();
    _timeout = Timer(_maxDuration, _finish);
    _controller.addListener(_onVideoChanged);
    _start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_precached) return;
    _precached = true;
    // Decoding these during the exit transition drops its first frames.
    for (final path in welcomeSlides) {
      precacheImage(AssetImage(path), context);
    }
  }

  Future<void> _start() async {
    try {
      await _controller.initialize();
      if (!mounted) return;
      setState(() {});
      await _controller.play();
    } catch (_) {
      _finish();
    }
  }

  void _onVideoChanged() {
    if (_controller.value.isCompleted || _controller.value.hasError) _finish();
  }

  void _finish() {
    if (_finished || !mounted) return;
    _finished = true;

    // WelcomeScreen only reacts to auth changes that happen after it opens, so
    // a session restored while the video played has to skip it here.
    final authState = context.read<AuthCubit>().state;
    final next = authState is Authenticated || authState is Guest
        ? AppRoutes.main
        : AppRoutes.welcome;

    final route = ModalRoute.of(context);
    final navigator = Navigator.of(context);
    if (route == null || route.isCurrent) {
      navigator.pushReplacement(AppRouteGenerator.splashExitRoute(next));
      return;
    }
    // A cold-start deep link is already above us: swap only this route so
    // that page survives.
    navigator.replace(
      oldRoute: route,
      newRoute: AppRouteGenerator.generateRoute(RouteSettings(name: next)),
    );
  }

  @override
  void dispose() {
    _timeout?.cancel();
    _controller.removeListener(_onVideoChanged);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: Colors.white,
        body: _controller.value.isInitialized
            ? SizedBox.expand(
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: _controller.value.size.width,
                    height: _controller.value.size.height,
                    child: VideoPlayer(_controller),
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

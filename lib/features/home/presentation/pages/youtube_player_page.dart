import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:youtube_player_iframe/youtube_player_iframe.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/widgets/playful_backdrop.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

class YoutubePlayerPage extends StatefulWidget {
  final String videoId;
  final String? title;
  final String? fallbackUrl;

  const YoutubePlayerPage({
    super.key,
    required this.videoId,
    this.title,
    this.fallbackUrl,
  });

  @override
  State<YoutubePlayerPage> createState() => _YoutubePlayerPageState();
}

class _YoutubePlayerPageState extends State<YoutubePlayerPage> {
  late final YoutubePlayerController _controller;
  late final StreamSubscription<YoutubePlayerValue> _sub;
  bool _handledError = false;

  Uri _defaultFallbackUri() {
    final url = widget.fallbackUrl?.trim();
    if (url != null && url.isNotEmpty) {
      final parsed = Uri.tryParse(url);
      if (parsed != null) return parsed;
    }
    return Uri.parse('https://www.youtube.com/watch?v=${widget.videoId}');
  }

  Future<void> _openExternalFallback() async {
    final uri = _defaultFallbackUri();
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController(
      params: const YoutubePlayerParams(
        showControls: true,
        showFullscreenButton: true,
        strictRelatedVideos: true,
      ),
    )..loadVideoById(videoId: widget.videoId);

    _sub = _controller.stream.listen((value) async {
      if (_handledError) return;
      if (!value.hasError) return;

      _handledError = true;
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('video_unavailable_open_on_youtube'.tr())),
      );

      await _openExternalFallback();
      if (mounted) Navigator.of(context).maybePop();
    });
  }

  @override
  void dispose() {
    _sub.cancel();
    _controller.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: SafeArea(
          child: Column(
            children: [
              _TopBar(title: widget.title ?? 'video_title'.tr()),
              Expanded(
                child: YoutubePlayerScaffold(
                  controller: _controller,
                  builder: (context, player) {
                    return Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ScreenFrame(child: player),
                            const SizedBox(height: 18),
                            const _EnjoyNote(),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _peach, width: 1.5),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: _ink,
                size: 20,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 20,
                fontWeight: FontWeight.w900,
                color: _ink,
              ),
            ),
          ),
          const SizedBox(width: 52),
        ],
      ),
    ).animate().fadeIn(duration: 350.ms).slideY(begin: -0.4, end: 0);
  }
}

/// White cinema frame with film-strip edges around the player.
class _ScreenFrame extends StatelessWidget {
  const _ScreenFrame({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: _peach, width: 2),
            boxShadow: [
              BoxShadow(
                color: _ember.first.withValues(alpha: 0.2),
                blurRadius: 30,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const _FilmStrip(),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: ColoredBox(color: Colors.black, child: child),
              ),
              const SizedBox(height: 6),
              const _FilmStrip(),
            ],
          ),
        )
        .animate()
        .fadeIn(duration: 500.ms)
        .scaleXY(begin: 0.92, end: 1, curve: Curves.easeOutBack);
  }
}

class _FilmStrip extends StatelessWidget {
  const _FilmStrip();

  static const _height = 18.0;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: _height,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: _peach,
        borderRadius: BorderRadius.circular(8),
      ),
      child: LayoutBuilder(
        builder: (context, c) {
          final n = (c.maxWidth / 18).floor().clamp(1, 60);
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              n,
              (_) => Container(
                width: 9,
                height: _height * 0.45,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(2.5),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// A small sun-coloured ticket stub wishing a good show.
class _EnjoyNote extends StatelessWidget {
  const _EnjoyNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: _sun.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('🍿', style: TextStyle(fontSize: 18))
              .animate(onPlay: (c) => c.repeat(reverse: true))
              .rotate(begin: -0.06, end: 0.06, duration: 900.ms),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              'enjoy_watching'.tr(),
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: _brown,
              ),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(delay: 300.ms, duration: 400.ms);
  }
}

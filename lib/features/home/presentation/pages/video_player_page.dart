import 'dart:async';

import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:video_player/video_player.dart';

import '../../../../core/widgets/playful_backdrop.dart';

const _ember = [Color(0xFFFF8A00), Color(0xFFE10000)];
const _cream = kPlayfulCream;
const _peach = Color(0xFFFFE3C7);
const _ink = Color(0xFF2B1A0E);
const _brown = Color(0xFF8A6A4A);
const _sun = Color(0xFFFFC23D);

class VideoPlayerPage extends StatefulWidget {
  final String videoUrl;

  const VideoPlayerPage({super.key, required this.videoUrl});

  @override
  State<VideoPlayerPage> createState() => _VideoPlayerPageState();
}

class _VideoPlayerPageState extends State<VideoPlayerPage> {
  VideoPlayerController? _controller;
  String? _errorMessage;
  bool _isInitializing = false;
  bool _overlayVisible = true;
  Timer? _hideTimer;

  /// Which side the last double-tap seek went (-1 back, 1 forward), and a key
  /// that changes on every seek so the ripple replays.
  int _seekSide = 0;
  int _seekKey = 0;

  static const _speeds = [1.0, 1.25, 1.5, 2.0];

  @override
  void initState() {
    super.initState();
    _initializePlayer();
  }

  Future<void> _initializePlayer() async {
    if (_isInitializing) return;

    setState(() {
      _isInitializing = true;
      _errorMessage = null;
    });

    try {
      await _controller?.dispose();

      _controller = VideoPlayerController.networkUrl(
        Uri.parse(widget.videoUrl),
        httpHeaders: {'User-Agent': 'Mozilla/5.0'},
      );

      await _controller!.initialize().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception('Video initialization timeout');
        },
      );

      if (mounted && _controller!.value.isInitialized) {
        await _controller!.play();
        setState(() => _isInitializing = false);
        _scheduleHide();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.toString();
          _isInitializing = false;
        });
      }
      await _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  bool get _isReady => _controller?.value.isInitialized ?? false;

  bool _hasEnded(VideoPlayerValue v) =>
      v.duration > Duration.zero && v.position >= v.duration;

  void _scheduleHide() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && (_controller?.value.isPlaying ?? false)) {
        setState(() => _overlayVisible = false);
      }
    });
  }

  void _showOverlay() {
    if (!_overlayVisible) setState(() => _overlayVisible = true);
    _scheduleHide();
  }

  void _togglePlay() {
    final c = _controller;
    if (c == null || !_isReady) return;
    HapticFeedback.lightImpact();
    if (c.value.isPlaying) {
      c.pause();
    } else {
      if (_hasEnded(c.value)) c.seekTo(Duration.zero);
      c.play();
    }
    _showOverlay();
  }

  void _replay() {
    final c = _controller;
    if (c == null || !_isReady) return;
    HapticFeedback.mediumImpact();
    c.seekTo(Duration.zero);
    c.play();
    _showOverlay();
  }

  void _seekBy(int seconds) {
    final c = _controller;
    if (c == null || !_isReady) return;
    HapticFeedback.selectionClick();
    final target = c.value.position + Duration(seconds: seconds);
    c.seekTo(
      target < Duration.zero
          ? Duration.zero
          : (target > c.value.duration ? c.value.duration : target),
    );
    setState(() {
      _seekSide = seconds.sign;
      _seekKey++;
    });
    _showOverlay();
  }

  void _cycleSpeed() {
    final c = _controller;
    if (c == null || !_isReady) return;
    final i = _speeds.indexOf(c.value.playbackSpeed);
    c.setPlaybackSpeed(_speeds[(i + 1) % _speeds.length]);
    HapticFeedback.selectionClick();
    _showOverlay();
  }

  void _toggleMute() {
    final c = _controller;
    if (c == null || !_isReady) return;
    c.setVolume(c.value.volume > 0 ? 0 : 1);
    HapticFeedback.selectionClick();
    _showOverlay();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: _cream,
        body: Stack(
          children: [
            const Positioned.fill(child: _MatineeGlow()),
            SafeArea(
              child: Column(
                children: [
                  _buildTopBar(context),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                      child: _buildVideoCard(),
                    ),
                  ),
                  _buildControlsPanel(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      child: Row(
        children: [
          Tooltip(
            message: 'close'.tr(),
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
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
          ),
          Expanded(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('🍿', style: TextStyle(fontSize: 20))
                    .animate(onPlay: (c) => c.repeat(reverse: true))
                    .rotate(begin: -0.06, end: 0.06, duration: 900.ms),
                const SizedBox(width: 8),
                Text(
                  'video_title'.tr(),
                  style: const TextStyle(
                    fontFamily: 'MontserratArabic',
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    color: _ink,
                  ),
                ),
              ],
            ),
          ),
          _speedChip(),
        ],
      ),
    ).animate().fadeIn(duration: 350.ms).slideY(begin: -0.4, end: 0);
  }

  Widget _speedChip() {
    if (!_isReady) return const SizedBox(width: 44);
    return ValueListenableBuilder<VideoPlayerValue>(
      valueListenable: _controller!,
      builder: (context, v, _) {
        final speed = v.playbackSpeed;
        final label =
            '${speed == speed.roundToDouble() ? speed.toInt() : speed}x';
        final fast = speed != 1;
        return GestureDetector(
          onTap: _cycleSpeed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: fast ? null : Colors.white,
              gradient: fast ? const LinearGradient(colors: _ember) : null,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: fast ? Colors.white : _peach,
                width: 1.5,
              ),
            ),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, a) =>
                  ScaleTransition(scale: a, child: child),
              child: Text(
                label,
                key: ValueKey(label),
                textDirection: TextDirection.ltr,
                style: TextStyle(
                  fontFamily: 'MontserratArabic',
                  color: fast ? Colors.white : _ink,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  /// The video hangs in a white cinema frame with a film strip running
  /// along its top and bottom edge.
  Widget _buildVideoCard() {
    final aspect = _isReady ? _controller!.value.aspectRatio : 9 / 16;
    const pad = 10.0;
    const strip = 18.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        // Fit the picture inside the space left after the frame and strips.
        // The 2px frame border eats into the box on every side too.
        const border = 2.0 * 2;
        final maxW = constraints.maxWidth - pad * 2 - border;
        final maxH = constraints.maxHeight - pad * 2 - strip * 2 - 12 - border;
        var w = maxW;
        var h = w / aspect;
        if (h > maxH) {
          h = maxH < 0 ? 0 : maxH;
          w = h * aspect;
        }

        return Center(
          child:
              Container(
                    width: w + pad * 2 + border,
                    padding: const EdgeInsets.all(pad),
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
                        const _FilmStrip(height: strip),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: w,
                          height: h,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20),
                            child: ColoredBox(
                              color: Colors.black,
                              child: _errorMessage != null
                                  ? _buildError()
                                  : _isReady
                                  ? _buildPlayerSurface()
                                  : _buildLoading(),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        const _FilmStrip(height: strip),
                      ],
                    ),
                  )
                  .animate()
                  .fadeIn(duration: 500.ms)
                  .scaleXY(begin: 0.92, end: 1, curve: Curves.easeOutBack),
        );
      },
    );
  }

  Widget _buildPlayerSurface() {
    return LayoutBuilder(
      builder: (context, constraints) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (_overlayVisible && !(_controller!.value.isPlaying)) {
            _togglePlay();
          } else if (_overlayVisible) {
            setState(() => _overlayVisible = false);
          } else {
            _showOverlay();
          }
        },
        onDoubleTapDown: (d) {
          final forward = d.localPosition.dx > constraints.maxWidth / 2;
          _seekBy(forward ? 10 : -10);
        },
        onDoubleTap: () {},
        child: ValueListenableBuilder<VideoPlayerValue>(
          valueListenable: _controller!,
          builder: (context, v, _) {
            final paused = !v.isPlaying;
            final ended = _hasEnded(v);
            return Stack(
              fit: StackFit.expand,
              children: [
                VideoPlayer(_controller!),
                // Soft vignette so the centre button stays readable.
                IgnorePointer(
                  child: AnimatedOpacity(
                    opacity: paused || _overlayVisible ? 1 : 0,
                    duration: const Duration(milliseconds: 250),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            Colors.black.withValues(alpha: paused ? 0.3 : 0),
                            Colors.black.withValues(alpha: 0.4),
                          ],
                          radius: 1.1,
                        ),
                      ),
                    ),
                  ),
                ),
                if (v.isBuffering) const Center(child: _EmberSpinner(size: 54)),
                if (_seekSide != 0)
                  Align(
                    alignment: Alignment(_seekSide * 0.6, 0),
                    child: _SeekRipple(
                      key: ValueKey(_seekKey),
                      forward: _seekSide > 0,
                    ),
                  ),
                Center(
                  child: IgnorePointer(
                    child: AnimatedScale(
                      scale: paused && !v.isBuffering ? 1 : 0.4,
                      duration: const Duration(milliseconds: 380),
                      curve: Curves.easeOutBack,
                      child: AnimatedOpacity(
                        opacity: paused && !v.isBuffering ? 1 : 0,
                        duration: const Duration(milliseconds: 220),
                        child: _PlayOrb(
                          size: 78,
                          icon: ended
                              ? Icons.replay_rounded
                              : Icons.play_arrow_rounded,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildLoading() {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_cream, _peach, _cream],
                ),
              ),
            )
            .animate(onPlay: (c) => c.repeat())
            .shimmer(
              duration: 1600.ms,
              color: Colors.white.withValues(alpha: 0.7),
            ),
        const Center(child: _EmberSpinner(size: 64)),
      ],
    );
  }

  Widget _buildError() {
    return ColoredBox(
      color: _cream,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
                  width: 82,
                  height: 82,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: _peach, width: 2),
                  ),
                  child: const Text('📼', style: TextStyle(fontSize: 40)),
                )
                .animate()
                .scaleXY(
                  begin: 0,
                  end: 1,
                  curve: Curves.elasticOut,
                  duration: 800.ms,
                )
                .then()
                .shake(hz: 3, duration: 400.ms),
            const SizedBox(height: 16),
            Text(
              'failed_load_video'.tr(),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                color: _ink,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _errorMessage!,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'MontserratArabic',
                color: _brown,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 18),
            GestureDetector(
              onTap: _initializePlayer,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: _ember),
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: _ember.last.withValues(alpha: 0.3),
                      blurRadius: 14,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.refresh_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'retry'.tr(),
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// The remote control: a white card with the timeline and the buttons.
  Widget _buildControlsPanel() {
    final panel = Container(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _peach, width: 2),
        boxShadow: [
          BoxShadow(
            color: _ember.first.withValues(alpha: 0.12),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      // Timelines and transport controls read left-to-right everywhere.
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: _isReady
            ? ValueListenableBuilder<VideoPlayerValue>(
                valueListenable: _controller!,
                builder: (context, v, _) => _panelContent(v),
              )
            : _panelContent(null),
      ),
    );

    return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              panel,
              const SizedBox(height: 10),
              Text(
                '👆👆  ${'video_double_tap_hint'.tr()}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'MontserratArabic',
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _brown,
                ),
              ),
            ],
          ),
        )
        .animate()
        .fadeIn(delay: 150.ms)
        .slideY(begin: 0.4, end: 0, curve: Curves.easeOutCubic);
  }

  Widget _panelContent(VideoPlayerValue? v) {
    final enabled = v != null;
    final playing = v?.isPlaying ?? false;
    final muted = (v?.volume ?? 1) == 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _ProgressBar(
          value: v,
          onSeek: (d) {
            _controller?.seekTo(d);
            _showOverlay();
          },
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _RemoteButton(
              icon: muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
              onTap: enabled ? _toggleMute : null,
              active: muted,
            ),
            _RemoteButton(
              icon: Icons.replay_10_rounded,
              size: 50,
              onTap: enabled ? () => _seekBy(-10) : null,
            ),
            GestureDetector(
              onTap: enabled ? _togglePlay : null,
              child: _PlayOrb(
                size: 66,
                icon: playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                dimmed: !enabled,
              ),
            ),
            _RemoteButton(
              icon: Icons.forward_10_rounded,
              size: 50,
              onTap: enabled ? () => _seekBy(10) : null,
            ),
            _RemoteButton(
              icon: Icons.restart_alt_rounded,
              tooltip: 'replay'.tr(),
              onTap: enabled ? _replay : null,
            ),
          ],
        ),
      ],
    );
  }
}

String _format(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
}

/// Ember-filled timeline on a peach track, with a thumb that swells while
/// dragging.
class _ProgressBar extends StatefulWidget {
  const _ProgressBar({required this.value, required this.onSeek});

  final VideoPlayerValue? value;
  final ValueChanged<Duration> onSeek;

  @override
  State<_ProgressBar> createState() => _ProgressBarState();
}

class _ProgressBarState extends State<_ProgressBar> {
  double? _drag;

  @override
  Widget build(BuildContext context) {
    final v = widget.value;
    final total = v?.duration ?? Duration.zero;
    final totalMs = total.inMilliseconds;
    final played = totalMs == 0
        ? 0.0
        : (v!.position.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final buffered = totalMs == 0 || v!.buffered.isEmpty
        ? 0.0
        : (v.buffered.last.end.inMilliseconds / totalMs).clamp(0.0, 1.0);
    final shown = _drag ?? played;
    const timeStyle = TextStyle(
      fontFamily: 'MontserratArabic',
      color: _brown,
      fontSize: 11.5,
      fontWeight: FontWeight.w800,
      fontFeatures: [FontFeature.tabularFigures()],
    );

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;
            double fraction(double dx) => (dx / w).clamp(0.0, 1.0);
            void commit() {
              if (_drag != null && totalMs > 0) {
                widget.onSeek(
                  Duration(milliseconds: (_drag! * totalMs).round()),
                );
              }
              setState(() => _drag = null);
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onHorizontalDragStart: totalMs == 0
                  ? null
                  : (d) => setState(() => _drag = fraction(d.localPosition.dx)),
              onHorizontalDragUpdate: totalMs == 0
                  ? null
                  : (d) => setState(() => _drag = fraction(d.localPosition.dx)),
              onHorizontalDragEnd: (_) => commit(),
              onTapDown: totalMs == 0
                  ? null
                  : (d) => setState(() => _drag = fraction(d.localPosition.dx)),
              onTapUp: (_) => commit(),
              child: SizedBox(
                height: 24,
                child: Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.centerLeft,
                  children: [
                    _track(w, _peach),
                    _track(w * buffered, _sun.withValues(alpha: 0.45)),
                    Container(
                      width: w * shown,
                      height: 8,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(colors: _ember),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    Positioned(
                      left: w * shown - (_drag != null ? 12 : 9),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        width: _drag != null ? 24 : 18,
                        height: _drag != null ? 24 : 18,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: _ember.first, width: 3.5),
                          boxShadow: [
                            BoxShadow(
                              color: _ember.last.withValues(alpha: 0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _format(
                _drag != null
                    ? Duration(milliseconds: (_drag! * totalMs).round())
                    : (v?.position ?? Duration.zero),
              ),
              style: timeStyle.copyWith(color: _ink),
            ),
            Text(_format(total), style: timeStyle),
          ],
        ),
      ],
    );
  }

  Widget _track(double width, Color color) => Container(
    width: width,
    height: 8,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(4),
    ),
  );
}

class _PlayOrb extends StatelessWidget {
  const _PlayOrb({required this.size, required this.icon, this.dimmed = false});

  final double size;
  final IconData icon;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: dimmed ? 0.5 : 1,
      duration: const Duration(milliseconds: 200),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _ember,
          ),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: _ember.last.withValues(alpha: 0.35),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutBack,
          transitionBuilder: (child, a) => RotationTransition(
            turns: Tween(begin: -0.2, end: 0.0).animate(a),
            child: ScaleTransition(scale: a, child: child),
          ),
          child: Icon(
            icon,
            key: ValueKey(icon),
            color: Colors.white,
            size: size * 0.48,
          ),
        ),
      ),
    );
  }
}

/// A round remote-control key: cream with a peach rim, ember when on.
class _RemoteButton extends StatefulWidget {
  const _RemoteButton({
    required this.icon,
    required this.onTap,
    this.size = 44,
    this.tooltip,
    this.active = false,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final String? tooltip;
  final bool active;

  @override
  State<_RemoteButton> createState() => _RemoteButtonState();
}

class _RemoteButtonState extends State<_RemoteButton> {
  bool _pressed = false;

  void _set(bool v) {
    if (_pressed != v) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final circle = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => _set(true) : null,
      onTapUp: enabled ? (_) => _set(false) : null,
      onTapCancel: () => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.86 : 1,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutBack,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.active ? null : _cream,
            gradient: widget.active
                ? const LinearGradient(colors: _ember)
                : null,
            border: Border.all(
              color: widget.active ? Colors.white : _peach,
              width: 1.5,
            ),
          ),
          child: Icon(
            widget.icon,
            color: widget.active
                ? Colors.white
                : _ink.withValues(alpha: enabled ? 1 : 0.3),
            size: widget.size * 0.48,
          ),
        ),
      ),
    );
    return widget.tooltip == null
        ? circle
        : Tooltip(message: widget.tooltip!, child: circle);
  }
}

/// A row of sprocket holes, like the edge of a strip of film.
class _FilmStrip extends StatelessWidget {
  const _FilmStrip({required this.height});

  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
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
                height: height * 0.45,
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

/// "+10 / -10" bubble that pops where the user double-tapped.
class _SeekRipple extends StatelessWidget {
  const _SeekRipple({super.key, required this.forward});

  final bool forward;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child:
          Container(
                width: 86,
                height: 86,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.85),
                  border: Border.all(color: _peach, width: 2),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      forward
                          ? Icons.fast_forward_rounded
                          : Icons.fast_rewind_rounded,
                      color: _ember.last,
                      size: 28,
                    ),
                    Text(
                      forward ? '+10' : '-10',
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontFamily: 'MontserratArabic',
                        color: _ink,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              )
              .animate()
              .scaleXY(
                begin: 0.5,
                end: 1,
                duration: 250.ms,
                curve: Curves.easeOutBack,
              )
              .then(delay: 350.ms)
              .fadeOut(duration: 300.ms),
    );
  }
}

class _EmberSpinner extends StatelessWidget {
  const _EmberSpinner({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: SweepGradient(
                colors: [Colors.transparent, _ember.first, _ember.last],
              ),
            ),
          ).animate(onPlay: (c) => c.repeat()).rotate(duration: 900.ms),
          Container(
            width: size - 10,
            height: size - 10,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
            ),
            child: Text('🍿', style: TextStyle(fontSize: size * 0.4))
                .animate(onPlay: (c) => c.repeat(reverse: true))
                .scaleXY(begin: 0.85, end: 1.1, duration: 600.ms),
          ),
        ],
      ),
    );
  }
}

/// Two soft ember lights that breathe behind the frame, like a lit
/// cinema hall before the film starts.
class _MatineeGlow extends StatelessWidget {
  const _MatineeGlow();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        children: [
          PositionedDirectional(
            top: -120,
            start: -90,
            child: _GlowBlob(color: _sun, size: 320),
          ),
          PositionedDirectional(
            bottom: -150,
            end: -110,
            child: _GlowBlob(color: _ember.first, size: 360),
          ),
        ],
      ),
    );
  }
}

class _GlowBlob extends StatelessWidget {
  const _GlowBlob({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                color.withValues(alpha: 0.28),
                color.withValues(alpha: 0),
              ],
            ),
          ),
        )
        .animate(onPlay: (c) => c.repeat(reverse: true))
        .scaleXY(
          begin: 0.9,
          end: 1.15,
          duration: 2400.ms,
          curve: Curves.easeInOut,
        );
  }
}

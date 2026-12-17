import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:iconsax/iconsax.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../pages/video_player_page.dart';
import '../pages/youtube_player_page.dart';

class HallVideoPlayer extends StatelessWidget {
  final String videoUrl;
  final String? coverUrl;

  /// Whether to draw the card's own "video" title row above the preview.
  final bool showHeader;

  const HallVideoPlayer({
    super.key,
    required this.videoUrl,
    this.coverUrl,
    this.showHeader = true,
  });

  static bool _isCloudinaryVideo(String url) {
    if (url.isEmpty) return false;
    return url.contains('cloudinary.com') || url.contains('res.cloudinary.com');
  }

  static bool _looksLikeStreamableFile(String url) {
    final lower = url.toLowerCase();
    return lower.contains('.mp4') ||
        lower.contains('.mov') ||
        lower.contains('.webm') ||
        lower.contains('.m3u8');
  }

  static String? _thumbnailFromCloudinaryOrFile(String videoUrl) {
    if (_isCloudinaryVideo(videoUrl)) {
      try {
        final uri = Uri.parse(videoUrl);
        if (uri.pathSegments.contains('upload')) {
          final uploadIndex = uri.pathSegments.indexOf('upload');
          if (uploadIndex >= 0 && uploadIndex < uri.pathSegments.length - 1) {
            final pathSegments = List<String>.from(uri.pathSegments);
            pathSegments.insert(
              uploadIndex + 1,
              'w_800,h_450,c_fill,q_auto,f_auto',
            );
            final thumbnailPath = pathSegments.join('/');
            return '${uri.scheme}://${uri.host}/$thumbnailPath';
          }
        }
        if (videoUrl.contains('.mp4') ||
            videoUrl.contains('.mov') ||
            videoUrl.contains('.webm')) {
          return videoUrl.replaceAll(RegExp(r'\.(mp4|mov|webm)$'), '.jpg');
        }
      } catch (_) {}
    }
    return null;
  }

  static Uri? _normalizedHttpUri(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return null;
    if (!s.startsWith('http://') && !s.startsWith('https://')) {
      s = 'https://$s';
    }
    final uri = Uri.tryParse(s);
    if (uri == null) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    if (uri.host.isEmpty) return null;
    return uri;
  }

  bool _canOpenAsVideo() {
    if (_extractVideoId(videoUrl) != null) return true;
    if (_isCloudinaryVideo(videoUrl) || _looksLikeStreamableFile(videoUrl)) {
      return true;
    }
    return _normalizedHttpUri(videoUrl) != null;
  }

  String? _extractVideoId(String url) {
    if (url.isEmpty) return null;

    final uri = Uri.tryParse(url);
    if (uri == null) return null;

    // Check for watch?v= format
    if (uri.host.contains('youtube.com') &&
        uri.pathSegments.contains('watch')) {
      return uri.queryParameters['v'];
    }

    // Check for youtu.be format
    if (uri.host.contains('youtu.be')) {
      return uri.pathSegments.isNotEmpty ? uri.pathSegments.first : null;
    }

    // Check for embed format
    if (uri.pathSegments.contains('embed')) {
      final embedIndex = uri.pathSegments.indexOf('embed');
      if (embedIndex < uri.pathSegments.length - 1) {
        return uri.pathSegments[embedIndex + 1];
      }
    }

    // Check for short format
    if (uri.host.contains('youtube.com') &&
        uri.pathSegments.contains('shorts')) {
      final shortsIndex = uri.pathSegments.indexOf('shorts');
      if (shortsIndex < uri.pathSegments.length - 1) {
        return uri.pathSegments[shortsIndex + 1];
      }
    }

    return null;
  }

  String _getYoutubeThumbnailUrl(String videoId) {
    return 'https://img.youtube.com/vi/$videoId/hqdefault.jpg';
  }

  Future<void> _openVideo(BuildContext context) async {
    try {
      final videoId = _extractVideoId(videoUrl);
      if (videoId != null && videoId.isNotEmpty) {
        if (!context.mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => YoutubePlayerPage(
              videoId: videoId,
              title: 'video'.tr(),
              fallbackUrl: videoUrl,
            ),
          ),
        );
        return;
      }

      if (_isCloudinaryVideo(videoUrl) || _looksLikeStreamableFile(videoUrl)) {
        if (!context.mounted) return;
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => VideoPlayerPage(videoUrl: videoUrl.trim()),
          ),
        );
        return;
      }

      final uri = _normalizedHttpUri(videoUrl);
      if (uri == null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('cannot_open_video'.tr()),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      if (!await canLaunchUrl(uri)) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('cannot_open_video'.tr()),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      try {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } catch (_) {
        try {
          await launchUrl(uri, mode: LaunchMode.platformDefault);
        } catch (_) {
          try {
            await launchUrl(uri, mode: LaunchMode.inAppWebView);
          } catch (_) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('cannot_open_video'.tr()),
                  backgroundColor: Colors.red,
                ),
              );
            }
          }
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('video_load_error'.tr()),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_canOpenAsVideo()) {
      return Card(
        margin: EdgeInsets.zero,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Icon(Iconsax.video_slash, color: Colors.red[300], size: 32),
              const SizedBox(height: 8),
              Text(
                'invalid_video_url'.tr(),
                style: TextStyle(color: Colors.red[300], fontSize: 14),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      );
    }

    final trimmedCover = coverUrl?.trim();
    final videoId = _extractVideoId(videoUrl);
    final String? previewUrl = (trimmedCover != null && trimmedCover.isNotEmpty)
        ? trimmedCover
        : (videoId != null && videoId.isNotEmpty)
        ? _getYoutubeThumbnailUrl(videoId)
        : _thumbnailFromCloudinaryOrFile(videoUrl);

    return Card(
      margin: EdgeInsets.zero,
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showHeader)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.start,
              children: [
                Icon(
                  Iconsax.video,
                  color: Theme.of(context).primaryColor,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  'video'.tr(),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          ClipRRect(
            borderRadius: showHeader
                ? const BorderRadius.only(
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(16),
                  )
                : BorderRadius.circular(16),
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (previewUrl != null && previewUrl.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: previewUrl,
                    width: double.infinity,
                    height: 220,
                    fit: BoxFit.cover,
                    placeholder: (context, url) => Container(
                      height: 220,
                      color: Colors.grey[300],
                      child: const Center(child: CircularProgressIndicator()),
                    ),
                    errorWidget: (context, url, error) => Container(
                      height: 220,
                      color: Colors.grey[300],
                      child: Icon(
                        Iconsax.video,
                        size: 48,
                        color: Colors.grey[600],
                      ),
                    ),
                  )
                else
                  Container(
                    width: double.infinity,
                    height: 220,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Theme.of(
                            context,
                          ).primaryColor.withValues(alpha: 0.45),
                          Theme.of(
                            context,
                          ).primaryColor.withValues(alpha: 0.85),
                        ],
                      ),
                    ),
                    child: Icon(
                      Iconsax.video,
                      size: 56,
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                // Dark overlay
                Container(
                  width: double.infinity,
                  height: 220,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.3),
                        Colors.black.withValues(alpha: 0.5),
                      ],
                    ),
                  ),
                ),
                // Play button
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _openVideo(context),
                    borderRadius: BorderRadius.circular(50),
                    child: Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: Theme.of(
                          context,
                        ).primaryColor.withValues(alpha: 0.9),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: const Icon(
                        Iconsax.play,
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

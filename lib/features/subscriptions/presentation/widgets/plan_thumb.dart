import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../../../../core/utils/url_utils.dart';

/// Plan picture, or [icon] on [background] when the plan has none or it fails to load.
class PlanThumb extends StatelessWidget {
  const PlanThumb({
    super.key,
    required this.imageUrl,
    required this.size,
    required this.icon,
    required this.iconColor,
    required this.background,
    this.borderRadius,
  });

  final String? imageUrl;
  final double size;
  final IconData icon;
  final Color iconColor;
  final Color background;

  /// Null draws a circle.
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: background,
      child: Center(child: Icon(icon, color: iconColor, size: size * 0.5)),
    );
    final url = resolveFileUrl(imageUrl?.trim());
    final child = url.isEmpty
        ? fallback
        : CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            placeholder: (_, _) => fallback,
            errorWidget: (_, _, _) => fallback,
          );
    return SizedBox.square(
      dimension: size,
      child: borderRadius == null
          ? ClipOval(child: child)
          : ClipRRect(borderRadius: borderRadius!, child: child),
    );
  }
}

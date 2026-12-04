import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

class AppIconAvatar extends StatelessWidget {
  const AppIconAvatar({
    super.key,
    required this.appName,
    this.iconBytes,
    this.size = 44,
    this.borderRadius = 12,
  });

  final String appName;
  final Uint8List? iconBytes;
  final double size;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;
    final bytes = iconBytes;

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tokens.elevatedSurface,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: tokens.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: bytes != null && bytes.isNotEmpty
          ? Image.memory(
              bytes,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => _FallbackInitials(
                appName: appName,
                size: size,
              ),
            )
          : _FallbackInitials(appName: appName, size: size),
    );
  }
}

class _FallbackInitials extends StatelessWidget {
  const _FallbackInitials({
    required this.appName,
    required this.size,
  });

  final String appName;
  final double size;

  @override
  Widget build(BuildContext context) {
    final trimmed = appName.trim();
    final letter = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '?';

    return Container(
      color: AppColors.emerald.withValues(alpha: 0.12),
      alignment: Alignment.center,
      child: Text(
        letter,
        style: TextStyle(
          color: AppColors.emerald,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.42,
        ),
      ),
    );
  }
}

import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/models/app_settings.dart';

class TokenRingGauge extends StatelessWidget {
  const TokenRingGauge({
    super.key,
    required this.title,
    required this.usedSeconds,
    required this.limitSeconds,
    required this.displayMode,
    this.size = 136,
  });

  final String title;
  final int usedSeconds;
  final int limitSeconds;
  final BudgetDisplayMode displayMode;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;
    final ratio = DurationFormatter.usedRatio(usedSeconds, limitSeconds);
    final isRemaining = displayMode == BudgetDisplayMode.remaining;
    final ringFraction =
        isRemaining ? (1.0 - ratio).clamp(0.0, 1.0) : ratio.clamp(0.0, 1.0);
    final ringColor = AppColors.colorForRatio(ratio);

    final mainDuration = isRemaining
        ? DurationFormatter.formatHoursMinutes(
            DurationFormatter.remainingSeconds(usedSeconds, limitSeconds),
          )
        : DurationFormatter.formatHoursMinutes(usedSeconds);
    final limitLabel = DurationFormatter.formatHoursMinutes(limitSeconds);
    final pct = isRemaining
        ? DurationFormatter.remainingPercent(usedSeconds, limitSeconds)
        : DurationFormatter.usedPercent(usedSeconds, limitSeconds);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0, end: ringFraction),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            builder: (context, animatedValue, _) {
              return CustomPaint(
                painter: _RingGaugePainter(
                  progress: animatedValue,
                  trackColor: tokens.progressTrack,
                  activeColor: ringColor,
                  strokeWidth: 11,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$pct%',
                        style: AppTheme.tabular(
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: ringColor,
                              ),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        mainDuration,
                        style: AppTheme.tabular(
                          Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: tokens.textPrimary,
                              ),
                        ),
                      ),
                      Text(
                        isRemaining ? 'of $limitLabel left' : 'of $limitLabel',
                        style: AppTheme.tabular(
                          Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: tokens.textSecondary,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
      ],
    );
  }
}

class _RingGaugePainter extends CustomPainter {
  const _RingGaugePainter({
    required this.progress,
    required this.trackColor,
    required this.activeColor,
    required this.strokeWidth,
  });

  final double progress;
  final Color trackColor;
  final Color activeColor;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawArc(rect, 0, math.pi * 2, false, trackPaint);

    if (progress > 0) {
      final activePaint = Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      final sweep = (math.pi * 2) * progress.clamp(0.0, 1.0);
      canvas.drawArc(rect, -math.pi / 2, sweep, false, activePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RingGaugePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.activeColor != activeColor ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

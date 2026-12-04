import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/models/app_settings.dart';

class BudgetProgressBar extends StatelessWidget {
  const BudgetProgressBar({
    super.key,
    required this.label,
    required this.usedSeconds,
    required this.limitSeconds,
    required this.displayMode,
    this.isMuted = false,
  });

  final String label;
  final int usedSeconds;
  final int limitSeconds;
  final BudgetDisplayMode displayMode;
  final bool isMuted;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;
    final ratio = DurationFormatter.usedRatio(usedSeconds, limitSeconds);
    final clampedProgress = ratio.clamp(0.0, 1.0);
    final barColor = isMuted
        ? tokens.textSecondary.withValues(alpha: 0.45)
        : AppColors.colorForRatio(ratio);

    final isRemaining = displayMode == BudgetDisplayMode.remaining;
    final timePrimary = isRemaining
        ? DurationFormatter.formatHoursMinutes(
            DurationFormatter.remainingSeconds(usedSeconds, limitSeconds),
          )
        : DurationFormatter.formatHoursMinutes(usedSeconds);
    final timeLimit = DurationFormatter.formatHoursMinutes(limitSeconds);
    final pct = isRemaining
        ? DurationFormatter.remainingPercent(usedSeconds, limitSeconds)
        : DurationFormatter.usedPercent(usedSeconds, limitSeconds);

    final valueLabel = isRemaining
        ? '$timePrimary / $timeLimit left'
        : '$timePrimary / $timeLimit';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: tokens.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              valueLabel,
              style: AppTheme.tabular(
                Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: tokens.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: barColor.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                isRemaining ? '$pct% left' : '$pct%',
                style: AppTheme.tabular(
                  Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: barColor,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 7,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: tokens.progressTrack),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: clampedProgress,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: barColor,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

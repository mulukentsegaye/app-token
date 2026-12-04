import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/permission_status.dart';
import '../providers/permissions_provider.dart';
import '../widgets/status_pill.dart';

class OnboardingPermissionsBanner extends ConsumerWidget {
  const OnboardingPermissionsBanner({
    super.key,
    required this.status,
    this.showWhenAllGranted = false,
  });

  final NativePermissionStatus status;
  final bool showWhenAllGranted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!showWhenAllGranted && status.allRecommendedGranted) {
      return const SizedBox.shrink();
    }

    final tokens = context.tokenColors;
    final notifier = ref.read(permissionsProvider.notifier);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: AppColors.emerald.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.verified_user_outlined,
                    color: AppColors.emerald,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        status.allCoreGranted
                            ? 'Recommended Protection'
                            : 'Complete Tracker Setup',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '100% on-device • Screen content is never read',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: tokens.textSecondary,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: tokens.elevatedSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: tokens.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 16,
                    color: tokens.textSecondary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'TokenGuard only detects which app window opens so your live timer starts on entry and vanishes the instant you leave.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: tokens.textSecondary,
                            height: 1.35,
                          ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _PermissionStepRow(
              stepNumber: '1',
              title: 'Live Timer Notifications',
              subtitle:
                  'Allows the ticking token counter to appear only while using tracked apps.',
              granted: status.notificationsGranted,
              actionLabel: 'Allow',
              onTap: () async {
                HapticFeedback.selectionClick();
                final granted = await notifier.requestNotifications();
                if (!granted) {
                  await notifier.openNotificationSettings();
                }
              },
            ),
            const Divider(height: 20),
            _PermissionStepRow(
              stepNumber: '2',
              title: 'Accessibility App Detector',
              subtitle:
                  'Zero-content foreground listener (canRetrieveWindowContent = false).',
              granted: status.accessibilityEnabled,
              actionLabel: 'Enable',
              onTap: () async {
                HapticFeedback.selectionClick();
                await notifier.openAccessibilitySettings();
              },
            ),
            const Divider(height: 20),
            _PermissionStepRow(
              stepNumber: '3',
              title: 'Unrestricted Background Battery',
              subtitle:
                  'Prevents OEM battery killers from pausing your session counter.',
              granted: status.batteryOptimizationExempt,
              actionLabel: 'Exempt',
              onTap: () async {
                HapticFeedback.selectionClick();
                await notifier.requestBatteryOptimizationExemption();
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PermissionStepRow extends StatelessWidget {
  const _PermissionStepRow({
    required this.stepNumber,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.actionLabel,
    required this.onTap,
  });

  final String stepNumber;
  final String title;
  final String subtitle;
  final bool granted;
  final String actionLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: granted
                ? AppColors.emerald.withValues(alpha: 0.14)
                : tokens.elevatedSurface,
            shape: BoxShape.circle,
            border: Border.all(
              color: granted ? AppColors.emerald : tokens.border,
            ),
          ),
          child: Text(
            stepNumber,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: granted ? AppColors.emerald : tokens.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  granted
                      ? StatusPill.granted()
                      : StatusPill.actionNeeded(),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: tokens.textSecondary,
                      height: 1.35,
                    ),
              ),
              if (!granted) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.tonal(
                    onPressed: onTap,
                    style: FilledButton.styleFrom(
                      backgroundColor:
                          AppColors.emerald.withValues(alpha: 0.12),
                      foregroundColor: AppColors.emerald,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: Text(
                      actionLabel,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

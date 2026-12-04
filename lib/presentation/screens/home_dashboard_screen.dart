import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/budget_status.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/app_usage_summary.dart';
import '../providers/live_tracker_provider.dart';
import '../providers/permissions_provider.dart';
import '../providers/settings_provider.dart';
import '../providers/usage_summary_provider.dart';
import '../widgets/app_icon_avatar.dart';
import '../widgets/budget_progress_bar.dart';
import '../widgets/status_pill.dart';
import 'add_edit_app_sheet.dart';
import 'app_detail_analytics_screen.dart';
import 'onboarding_permissions_banner.dart';
import 'settings_screen.dart';

class HomeDashboardScreen extends ConsumerStatefulWidget {
  const HomeDashboardScreen({super.key});

  @override
  ConsumerState<HomeDashboardScreen> createState() =>
      _HomeDashboardScreenState();
}

class _HomeDashboardScreenState extends ConsumerState<HomeDashboardScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(permissionsProvider.notifier).refresh();
      ref.read(usageRefreshTickProvider.notifier).bump();
      ref.read(liveTrackerProvider.notifier).refreshSnapshot();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;
    final permissionsAsync = ref.watch(permissionsProvider);
    final summariesAsync = ref.watch(appSummariesProvider);
    final health = ref.watch(overallTokenHealthProvider);
    final settings =
        ref.watch(settingsProvider).asData?.value ?? const AppSettings();
    final liveState = ref.watch(liveTrackerProvider);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.shield_outlined,
                color: AppColors.emerald,
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            const Text('TokenGuard'),
          ],
        ),
        actions: [
          if (liveState.isTracking)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: StatusPill(
                label: DurationFormatter.formatLiveTimer(
                  liveState.sessionSeconds,
                ),
                color: AppColors.emerald,
                icon: Icons.bolt_rounded,
                compact: true,
              ),
            ),
          IconButton(
            tooltip: 'Settings',
            onPressed: () {
              HapticFeedback.selectionClick();
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SettingsScreen(),
                ),
              );
            },
            icon: const Icon(Icons.tune_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: RefreshIndicator(
        color: AppColors.emerald,
        onRefresh: () async {
          await ref.read(permissionsProvider.notifier).refresh();
          ref.read(usageRefreshTickProvider.notifier).bump();
        },
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
              sliver: SliverList.list(
                children: [
                  permissionsAsync.when(
                    loading: () => const SizedBox.shrink(),
                    error: (_, _) => const SizedBox.shrink(),
                    data: (status) {
                      if (status.allRecommendedGranted) {
                        return const SizedBox.shrink();
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: OnboardingPermissionsBanner(status: status),
                      );
                    },
                  ),
                  _OverallTokenHealthCard(
                    health: health,
                    displayMode: settings.displayMode,
                  ),
                  const SizedBox(height: 22),
                  Row(
                    children: [
                      Text(
                        'Tracked Apps',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const Spacer(),
                      if (health.activeAppCount > 0 || health.pausedAppCount > 0)
                        Text(
                          '${health.activeAppCount} active'
                          '${health.pausedAppCount > 0 ? ' • ${health.pausedAppCount} paused' : ''}',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: tokens.textSecondary,
                                  ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  summariesAsync.when(
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                    error: (error, _) => Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text('Error loading tracked apps: $error'),
                      ),
                    ),
                    data: (summaries) {
                      if (summaries.isEmpty) {
                        return _EmptyTrackedAppsState(
                          onAddPressed: () => AddEditAppSheet.show(context),
                        );
                      }
                      return Column(
                        children: [
                          for (var i = 0; i < summaries.length; i++) ...[
                            _TrackedAppCard(
                              summary: summaries[i],
                              displayMode: settings.displayMode,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => AppDetailAnalyticsScreen(
                                      packageName: summaries[i].app.packageName,
                                    ),
                                  ),
                                );
                              },
                            ),
                            if (i != summaries.length - 1)
                              const SizedBox(height: 12),
                          ],
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          HapticFeedback.lightImpact();
          AddEditAppSheet.show(context);
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Track App',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
    );
  }
}

class _OverallTokenHealthCard extends StatelessWidget {
  const _OverallTokenHealthCard({
    required this.health,
    required this.displayMode,
  });

  final OverallTokenHealth health;
  final BudgetDisplayMode displayMode;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;
    final dailyRatio = DurationFormatter.usedRatio(
      health.totalDailyUsedSeconds,
      health.totalDailyBudgetSeconds,
    );
    final status = BudgetHealthStatus.fromRatio(dailyRatio);
    final statusColor = health.totalDailyBudgetSeconds == 0
        ? AppColors.emerald
        : AppColors.statusColor(status);

    final statusTitle = switch (status) {
      BudgetHealthStatus.healthy => 'Healthy',
      BudgetHealthStatus.warning => '75%+ Used',
      BudgetHealthStatus.depleted => 'Depleted',
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Overall Token Health',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                StatusPill(
                  label: health.totalDailyBudgetSeconds == 0
                      ? 'Ready'
                      : statusTitle,
                  color: statusColor,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (health.totalDailyBudgetSeconds == 0)
              Text(
                'Add an app like Telegram or PUBG Mobile below to start tracking your daily and weekly Time Tokens.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: tokens.textSecondary,
                      height: 1.4,
                    ),
              )
            else ...[
              BudgetProgressBar(
                label: 'Today Total',
                usedSeconds: health.totalDailyUsedSeconds,
                limitSeconds: health.totalDailyBudgetSeconds,
                displayMode: displayMode,
              ),
              const SizedBox(height: 14),
              BudgetProgressBar(
                label: 'This Week Total',
                usedSeconds: health.totalWeeklyUsedSeconds,
                limitSeconds: health.totalWeeklyBudgetSeconds,
                displayMode: displayMode,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _TrackedAppCard extends StatelessWidget {
  const _TrackedAppCard({
    required this.summary,
    required this.displayMode,
    required this.onTap,
  });

  final AppUsageSummary summary;
  final BudgetDisplayMode displayMode;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;
    final app = summary.app;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  AppIconAvatar(
                    appName: app.appName,
                    iconBytes: summary.iconBytes,
                    size: 44,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          app.appName,
                          style:
                              Theme.of(context).textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          summary.isCurrentlyForeground
                              ? 'Active now • ${DurationFormatter.formatLiveTimer(summary.activeSessionSeconds)}'
                              : app.packageName,
                          style: AppTheme.tabular(
                            Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: summary.isCurrentlyForeground
                                      ? AppColors.emerald
                                      : tokens.textSecondary,
                                  fontWeight: summary.isCurrentlyForeground
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (summary.isCurrentlyForeground)
                    StatusPill(
                      label: 'Live',
                      color: AppColors.emerald,
                      icon: Icons.radio_button_checked_rounded,
                      compact: true,
                    )
                  else
                    StatusPill(
                      label: app.isActive ? 'Active' : 'Paused',
                      color: app.isActive
                          ? AppColors.emerald
                          : tokens.textSecondary,
                      compact: true,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              BudgetProgressBar(
                label: 'Daily',
                usedSeconds: summary.effectiveDailyUsedSeconds,
                limitSeconds: app.dailyLimitSeconds,
                displayMode: displayMode,
                isMuted: !app.isActive,
              ),
              const SizedBox(height: 12),
              BudgetProgressBar(
                label: 'Weekly',
                usedSeconds: summary.effectiveWeeklyUsedSeconds,
                limitSeconds: app.weeklyLimitSeconds,
                displayMode: displayMode,
                isMuted: !app.isActive,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyTrackedAppsState extends StatelessWidget {
  const _EmptyTrackedAppsState({required this.onAddPressed});

  final VoidCallback onAddPressed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 36),
        child: Column(
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.hourglass_bottom_rounded,
                color: AppColors.emerald,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No apps tracked yet',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              'Set a daily and weekly Time Token budget for distracting apps and watch your live counter appear only while they are open.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: tokens.textSecondary,
                    height: 1.45,
                  ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAddPressed,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.emerald,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text(
                'Add First App',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

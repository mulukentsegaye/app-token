import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/app_usage_summary.dart';
import '../../domain/models/usage_session.dart';
import '../providers/settings_provider.dart';
import '../providers/tracked_apps_provider.dart';
import '../providers/usage_summary_provider.dart';
import '../widgets/app_icon_avatar.dart';
import '../widgets/status_pill.dart';
import '../widgets/token_ring_gauge.dart';
import 'add_edit_app_sheet.dart';

class AppDetailAnalyticsScreen extends ConsumerWidget {
  const AppDetailAnalyticsScreen({
    super.key,
    required this.packageName,
  });

  final String packageName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detailAsync = ref.watch(appDetailAnalyticsProvider(packageName));
    final settings =
        ref.watch(settingsProvider).asData?.value ?? const AppSettings();
    final tokens = context.tokenColors;

    return Scaffold(
      appBar: AppBar(
        title: const Text('App Analytics'),
        actions: [
          detailAsync.maybeWhen(
            data: (detail) {
              if (detail == null) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Edit Limits',
                onPressed: () {
                  HapticFeedback.selectionClick();
                  AddEditAppSheet.show(
                    context,
                    existingApp: detail.summary.app,
                    existingIconBytes: detail.summary.iconBytes,
                  );
                },
                icon: const Icon(Icons.edit_outlined),
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: detailAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Unable to load analytics: $err'),
          ),
        ),
        data: (detail) {
          if (detail == null) {
            return const Center(
              child: Text('This app is no longer tracked.'),
            );
          }

          final summary = detail.summary;
          final app = summary.app;

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
            children: [
              // App Identity Header Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      AppIconAvatar(
                        appName: app.appName,
                        iconBytes: summary.iconBytes,
                        size: 52,
                        borderRadius: 14,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              app.appName,
                              style: Theme.of(context).textTheme.titleLarge,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              app.packageName,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: tokens.textSecondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (summary.isCurrentlyForeground)
                        StatusPill(
                          label: DurationFormatter.formatLiveTimer(
                            summary.activeSessionSeconds,
                          ),
                          color: AppColors.emerald,
                          icon: Icons.bolt_rounded,
                        )
                      else
                        StatusPill(
                          label: app.isActive ? 'Active' : 'Paused',
                          color: app.isActive
                              ? AppColors.emerald
                              : tokens.textSecondary,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Dual Token Rings Card
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 20,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      TokenRingGauge(
                        title: 'Daily Tokens',
                        usedSeconds: summary.effectiveDailyUsedSeconds,
                        limitSeconds: app.dailyLimitSeconds,
                        displayMode: settings.displayMode,
                      ),
                      TokenRingGauge(
                        title: 'Weekly Tokens',
                        usedSeconds: summary.effectiveWeeklyUsedSeconds,
                        limitSeconds: app.weeklyLimitSeconds,
                        displayMode: settings.displayMode,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 7-Day Usage Bar Chart
              _SevenDayUsageChartCard(
                days: detail.last7Days,
                dailyLimitSeconds: app.dailyLimitSeconds,
              ),
              const SizedBox(height: 16),

              // Quick Controls Card
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      value: app.isActive,
                      activeThumbColor: AppColors.emerald,
                      title: const Text(
                        'Active Tracking',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        app.isActive
                            ? 'Live counter triggers when this app opens'
                            : 'Tracking paused without deleting history',
                      ),
                      onChanged: (next) {
                        HapticFeedback.selectionClick();
                        ref.read(trackedAppsProvider.notifier).setActive(
                              packageName: app.packageName,
                              isActive: next,
                            );
                      },
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.tune_rounded),
                      title: const Text(
                        'Edit Daily & Weekly Limits',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${DurationFormatter.formatCompactBudget(app.dailyLimitSeconds)} daily • '
                        '${DurationFormatter.formatCompactBudget(app.weeklyLimitSeconds)} weekly',
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        AddEditAppSheet.show(
                          context,
                          existingApp: app,
                          existingIconBytes: summary.iconBytes,
                        );
                      },
                    ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.crimson,
                      ),
                      title: const Text(
                        'Remove App from TokenGuard',
                        style: TextStyle(
                          color: AppColors.crimson,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: const Text(
                        'Soft-deletes app budget while keeping database schema safe',
                      ),
                      onTap: () => _confirmDelete(context, ref, app.appName),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Recent Session History
              Text(
                'Recent Sessions',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 10),
              if (detail.recentSessions.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'No recorded sessions yet. Sessions appear automatically after you open and leave ${app.appName}.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < detail.recentSessions.length; i++) ...[
                        _SessionHistoryRow(session: detail.recentSessions[i]),
                        if (i != detail.recentSessions.length - 1)
                          const Divider(),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    String appName,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('Remove $appName?'),
          content: const Text(
            'TokenGuard will stop tracking this app and hide its live notification.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.crimson,
                foregroundColor: Colors.white,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await ref
          .read(trackedAppsProvider.notifier)
          .removeTrackedApp(packageName);
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    }
  }
}

class _SevenDayUsageChartCard extends StatelessWidget {
  const _SevenDayUsageChartCard({
    required this.days,
    required this.dailyLimitSeconds,
  });

  final List<DailyUsagePoint> days;
  final int dailyLimitSeconds;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;
    final limitMinutes = dailyLimitSeconds / 60.0;
    final maxUsedMinutes = days.fold<double>(
      0,
      (best, item) => math.max(best, item.usedSeconds / 60.0),
    );
    final rawMaxY = math.max(limitMinutes * 1.25, maxUsedMinutes * 1.15);
    final maxY = math.max(30.0, (rawMaxY / 15.0).ceil() * 15.0);
    final weekdayFormat = DateFormat('E');

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Last 7 Days',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const Spacer(),
                Row(
                  children: [
                    Container(
                      width: 14,
                      height: 2,
                      color: AppColors.amber,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Limit (${DurationFormatter.formatCompactBudget(dailyLimitSeconds)})',
                      style: AppTheme.tabular(
                        Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: tokens.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 196,
              child: BarChart(
                BarChartData(
                  minY: 0,
                  maxY: maxY,
                  alignment: BarChartAlignment.spaceAround,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: maxY / 3,
                    getDrawingHorizontalLine: (_) => FlLine(
                      color: tokens.border.withValues(alpha: 0.7),
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      HorizontalLine(
                        y: limitMinutes,
                        color: AppColors.amber,
                        strokeWidth: 1.6,
                        dashArray: [6, 4],
                        label: HorizontalLineLabel(
                          show: false,
                        ),
                      ),
                    ],
                  ),
                  barTouchData: BarTouchData(
                    enabled: true,
                    touchTooltipData: BarTouchTooltipData(
                      tooltipBorderRadius: BorderRadius.circular(10),
                      getTooltipColor: (_) => tokens.elevatedSurface,
                      tooltipBorder: BorderSide(color: tokens.border),
                      getTooltipItem: (group, groupIndex, rod, rodIndex) {
                        final point = days[groupIndex];
                        return BarTooltipItem(
                          '${DateFormat('MMM d').format(point.date)}\n'
                          '${DurationFormatter.formatHoursMinutes(point.usedSeconds)}',
                          AppTheme.tabular(
                            Theme.of(context).textTheme.labelMedium?.copyWith(
                                  color: tokens.textPrimary,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        );
                      },
                    ),
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 42,
                        interval: maxY / 3,
                        getTitlesWidget: (value, meta) {
                          if (value <= 0) {
                            return Text(
                              '0m',
                              style: AppTheme.tabular(
                                Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: tokens.textSecondary),
                              ),
                            );
                          }
                          final secs = (value * 60).round();
                          return Text(
                            DurationFormatter.formatCompactBudget(secs),
                            style: AppTheme.tabular(
                              Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: tokens.textSecondary),
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 28,
                        getTitlesWidget: (value, meta) {
                          final index = value.toInt();
                          if (index < 0 || index >= days.length) {
                            return const SizedBox.shrink();
                          }
                          final isToday = index == days.length - 1;
                          return Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              isToday
                                  ? 'Today'
                                  : weekdayFormat.format(days[index].date),
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: isToday
                                        ? AppColors.emerald
                                        : tokens.textSecondary,
                                    fontWeight: isToday
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                  ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < days.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: days[i].usedSeconds / 60.0,
                            width: 18,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                            color: AppColors.colorForRatio(
                              DurationFormatter.usedRatio(
                                days[i].usedSeconds,
                                dailyLimitSeconds,
                              ),
                            ),
                            backDrawRodData: BackgroundBarChartRodData(
                              show: true,
                              toY: maxY,
                              color: tokens.progressTrack.withValues(
                                alpha: 0.45,
                              ),
                            ),
                          ),
                        ],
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
}

class _SessionHistoryRow extends StatelessWidget {
  const _SessionHistoryRow({required this.session});

  final UsageSession session;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;
    final startLocal = session.startedAt.toLocal();
    final endLocal = session.endedAt.toLocal();
    final dateLabel = DateFormat('EEE, MMM d').format(startLocal);
    final timeFormat = DateFormat('h:mm a');
    final durationLabel = session.durationSeconds >= 60
        ? DurationFormatter.formatHoursMinutes(session.durationSeconds)
        : '${session.durationSeconds}s';

    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: AppColors.emerald.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(
          Icons.schedule_rounded,
          size: 18,
          color: AppColors.emerald,
        ),
      ),
      title: Text(
        '${timeFormat.format(startLocal)} – ${timeFormat.format(endLocal)}',
        style: AppTheme.tabular(
          Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: tokens.textPrimary,
                fontWeight: FontWeight.w600,
              ),
        ),
      ),
      subtitle: Text(
        dateLabel,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: tokens.textSecondary,
            ),
      ),
      trailing: Text(
        durationLabel,
        style: AppTheme.tabular(
          Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.emerald,
              ),
        ),
      ),
    );
  }
}

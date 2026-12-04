import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/duration_formatter.dart';
import '../../domain/models/installed_app_info.dart';
import '../../domain/models/tracked_app.dart';
import '../providers/installed_apps_provider.dart';
import '../providers/tracked_apps_provider.dart';
import '../widgets/app_icon_avatar.dart';
import '../widgets/status_pill.dart';

class AddEditAppSheet extends ConsumerStatefulWidget {
  const AddEditAppSheet({
    super.key,
    this.existingApp,
    this.existingIconBytes,
  });

  final TrackedApp? existingApp;
  final Uint8List? existingIconBytes;

  static Future<bool?> show(
    BuildContext context, {
    TrackedApp? existingApp,
    Uint8List? existingIconBytes,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => AddEditAppSheet(
        existingApp: existingApp,
        existingIconBytes: existingIconBytes,
      ),
    );
  }

  @override
  ConsumerState<AddEditAppSheet> createState() => _AddEditAppSheetState();
}

class _AddEditAppSheetState extends ConsumerState<AddEditAppSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  InstalledAppInfo? _selectedApp;

  late int _dailyMinutes;
  late int _weeklyMinutes;
  bool _weeklyCustomized = false;
  bool _isSaving = false;

  bool get _isEditing => widget.existingApp != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingApp;
    if (existing != null) {
      _selectedApp = InstalledAppInfo(
        packageName: existing.packageName,
        appName: existing.appName,
        iconBytes: widget.existingIconBytes,
      );
      _dailyMinutes = (existing.dailyLimitSeconds / 60).round().clamp(15, 720);
      _weeklyMinutes =
          (existing.weeklyLimitSeconds / 60).round().clamp(15, 5040);
      _weeklyCustomized = _weeklyMinutes != _dailyMinutes * 7;
    } else {
      _dailyMinutes = 60;
      _weeklyMinutes = 420;
      _weeklyCustomized = false;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _updateDailyMinutes(int newDailyMinutes) {
    final clamped = newDailyMinutes.clamp(
      AppConstants.minDailyLimitSeconds ~/ 60,
      AppConstants.maxDailyLimitSeconds ~/ 60,
    );
    setState(() {
      _dailyMinutes = clamped;
      if (!_weeklyCustomized) {
        _weeklyMinutes = (clamped * 7).clamp(
          AppConstants.minWeeklyLimitSeconds ~/ 60,
          AppConstants.maxWeeklyLimitSeconds ~/ 60,
        );
      } else if (_weeklyMinutes < clamped) {
        _weeklyMinutes = clamped;
      }
    });
  }

  void _updateWeeklyMinutes(int newWeeklyMinutes) {
    final clamped = newWeeklyMinutes.clamp(
      _dailyMinutes,
      AppConstants.maxWeeklyLimitSeconds ~/ 60,
    );
    setState(() {
      _weeklyCustomized = true;
      _weeklyMinutes = clamped;
    });
  }

  Future<void> _save() async {
    final target = _selectedApp;
    if (target == null || _isSaving) return;

    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    try {
      await ref.read(trackedAppsProvider.notifier).upsertTrackedApp(
            packageName: target.packageName,
            appName: target.appName,
            dailyLimitSeconds: _dailyMinutes * 60,
            weeklyLimitSeconds: _weeklyMinutes * 60,
            isActive: widget.existingApp?.isActive ?? true,
          );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final selected = _selectedApp;

    return Padding(
      padding: EdgeInsets.only(bottom: viewInsets.bottom),
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: selected == null ? 0.85 : 0.72,
        minChildSize: 0.5,
        maxChildSize: 0.94,
        builder: (context, scrollController) {
          return Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: tokens.border,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 16, 10),
                child: Row(
                  children: [
                    if (selected != null && !_isEditing) ...[
                      IconButton(
                        onPressed: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedApp = null);
                        },
                        icon: const Icon(Icons.arrow_back_rounded),
                        tooltip: 'Choose another app',
                      ),
                      const SizedBox(width: 4),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _isEditing
                                ? 'Edit Token Limits'
                                : (selected == null
                                    ? 'Select App to Track'
                                    : 'Set Time Token Budget'),
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            selected == null
                                ? 'Pick an installed app to set daily & weekly limits'
                                : selected.packageName,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: tokens.textSecondary,
                                    ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(false),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: selected == null
                    ? _buildAppPicker(scrollController)
                    : _buildBudgetConfigurator(scrollController, selected),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAppPicker(ScrollController scrollController) {
    final tokens = context.tokenColors;
    final installedAsync = ref.watch(installedAppsProvider);
    final trackedList = ref.watch(trackedAppsProvider).asData?.value ?? const [];
    final trackedByPackage = {
      for (final app in trackedList) app.packageName: app,
    };

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
          child: TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _searchQuery = value.trim()),
            decoration: InputDecoration(
              hintText: 'Search apps (e.g., Telegram, PUBG, YouTube)...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                      icon: const Icon(Icons.clear_rounded),
                    )
                  : null,
            ),
          ),
        ),
        Expanded(
          child: installedAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(),
            ),
            error: (err, _) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.apps_outage_rounded,
                      size: 40,
                      color: tokens.textSecondary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Could not load installed apps',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '$err',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            data: (apps) {
              final query = _searchQuery.toLowerCase();
              final filtered = query.isEmpty
                  ? apps
                  : apps.where((app) {
                      return app.appName.toLowerCase().contains(query) ||
                          app.packageName.toLowerCase().contains(query);
                    }).toList();

              if (filtered.isEmpty) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      apps.isEmpty
                          ? 'No launchable apps detected on this device.'
                          : 'No installed apps match "$_searchQuery".',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                );
              }

              return ListView.separated(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: filtered.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final app = filtered[index];
                  final existing = trackedByPackage[app.packageName];

                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _selectedApp = app;
                        if (existing != null) {
                          _dailyMinutes =
                              (existing.dailyLimitSeconds / 60).round();
                          _weeklyMinutes =
                              (existing.weeklyLimitSeconds / 60).round();
                          _weeklyCustomized =
                              _weeklyMinutes != _dailyMinutes * 7;
                        }
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.elevatedSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: tokens.border),
                      ),
                      child: Row(
                        children: [
                          AppIconAvatar(
                            appName: app.appName,
                            iconBytes: app.iconBytes,
                            size: 42,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  app.appName,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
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
                          if (existing != null)
                            StatusPill.granted(label: 'Tracked')
                          else
                            Icon(
                              Icons.chevron_right_rounded,
                              color: tokens.textSecondary,
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildBudgetConfigurator(
    ScrollController scrollController,
    InstalledAppInfo app,
  ) {
    final tokens = context.tokenColors;
    final dailyPresets = [30, 60, 120, 180, 240];

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: tokens.elevatedSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: tokens.border),
          ),
          child: Row(
            children: [
              AppIconAvatar(
                appName: app.appName,
                iconBytes: app.iconBytes,
                size: 48,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      app.appName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      app.packageName,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: tokens.textSecondary,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Row(
          children: [
            Text(
              'Daily Token Limit',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                DurationFormatter.formatCompactBudget(_dailyMinutes * 60),
                style: AppTheme.tabular(
                  Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.emerald,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: AppColors.emerald,
            thumbColor: AppColors.emerald,
            inactiveTrackColor: tokens.progressTrack,
            overlayColor: AppColors.emerald.withValues(alpha: 0.14),
          ),
          child: Slider(
            value: _dailyMinutes.toDouble(),
            min: 15,
            max: 720,
            divisions: (720 - 15) ~/ 15,
            onChanged: (val) {
              HapticFeedback.selectionClick();
              final snapped = ((val / 15).round() * 15).clamp(15, 720);
              _updateDailyMinutes(snapped);
            },
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: dailyPresets.map((mins) {
            final selected = _dailyMinutes == mins;
            return ChoiceChip(
              label: Text(DurationFormatter.formatCompactBudget(mins * 60)),
              selected: selected,
              selectedColor: AppColors.emerald.withValues(alpha: 0.16),
              labelStyle: TextStyle(
                color: selected ? AppColors.emerald : tokens.textPrimary,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
              side: BorderSide(
                color: selected ? AppColors.emerald : tokens.border,
              ),
              onSelected: (_) {
                HapticFeedback.selectionClick();
                _updateDailyMinutes(mins);
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Weekly Token Limit',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                Text(
                  _weeklyCustomized
                      ? 'Custom weekly cap'
                      : 'Auto-suggested (Daily × 7)',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: tokens.textSecondary,
                      ),
                ),
              ],
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.emerald.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                DurationFormatter.formatCompactBudget(_weeklyMinutes * 60),
                style: AppTheme.tabular(
                  Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.emerald,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: AppColors.emerald,
            thumbColor: AppColors.emerald,
            inactiveTrackColor: tokens.progressTrack,
            overlayColor: AppColors.emerald.withValues(alpha: 0.14),
          ),
          child: Slider(
            value: _weeklyMinutes.toDouble(),
            min: _dailyMinutes.toDouble(),
            max: 5040,
            divisions: ((5040 - _dailyMinutes) ~/ 30).clamp(1, 200),
            onChanged: (val) {
              HapticFeedback.selectionClick();
              final snapped =
                  ((val / 30).round() * 30).clamp(_dailyMinutes, 5040);
              _updateWeeklyMinutes(snapped);
            },
          ),
        ),
        if (_weeklyCustomized)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                HapticFeedback.selectionClick();
                setState(() {
                  _weeklyCustomized = false;
                  _weeklyMinutes = (_dailyMinutes * 7).clamp(15, 5040);
                });
              },
              icon: const Icon(Icons.sync_rounded, size: 16),
              label: const Text('Reset to Daily × 7'),
            ),
          ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 52,
          child: FilledButton(
            onPressed: _isSaving ? null : _save,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.emerald,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    _isEditing ? 'Save Changes' : 'Start Tracking App',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

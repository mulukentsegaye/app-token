import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_time_utils.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/backup_payload.dart';
import '../../domain/models/permission_status.dart';
import '../providers/live_tracker_provider.dart';
import '../providers/permissions_provider.dart';
import '../providers/repository_providers.dart';
import '../providers/settings_provider.dart';
import '../providers/tracked_apps_provider.dart';
import '../widgets/status_pill.dart';
import 'onboarding_permissions_banner.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _isBackingUp = false;

  Future<void> _exportJsonBackup() async {
    if (_isBackingUp) return;
    setState(() => _isBackingUp = true);
    HapticFeedback.selectionClick();

    try {
      final repo = ref.read(tokenRepositoryProvider);
      final native = ref.read(nativeTrackerServiceProvider);
      final payload = await repo.exportBackup();
      final dateStamp = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final exported = await native.exportBackupJson(
        fileName: 'tokenguard_backup_$dateStamp.json',
        jsonContent: payload.toPrettyJson(),
      );
      if (mounted && exported) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Backup exported (${payload.trackedApps.length} apps, ${payload.usageSessions.length} sessions).',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  Future<void> _importJsonBackup() async {
    if (_isBackingUp) return;
    setState(() => _isBackingUp = true);
    HapticFeedback.selectionClick();

    try {
      final native = ref.read(nativeTrackerServiceProvider);
      final rawJson = await native.importBackupJson();
      if (rawJson == null || rawJson.trim().isEmpty) {
        return;
      }

      final payload = BackupPayload.fromJsonString(rawJson);
      final repo = ref.read(tokenRepositoryProvider);
      await repo.importBackup(payload);

      ref.invalidate(settingsProvider);
      await ref.read(trackedAppsProvider.notifier).refreshFromStorage();
      ref.read(usageRefreshTickProvider.notifier).bump();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Restored ${payload.trackedApps.length} apps and ${payload.usageSessions.length} sessions.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Import failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isBackingUp = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;
    final settings =
        ref.watch(settingsProvider).asData?.value ?? const AppSettings();
    final notifier = ref.read(settingsProvider.notifier);
    final permissions = ref.watch(permissionsProvider).asData?.value ??
        const NativePermissionStatus.unknown();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          _SectionLabel(label: 'Appearance & Display'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Theme Mode',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<AppThemePreference>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: AppThemePreference.system,
                          label: Text('System'),
                          icon: Icon(Icons.brightness_auto_rounded, size: 16),
                        ),
                        ButtonSegment(
                          value: AppThemePreference.light,
                          label: Text('Light'),
                          icon: Icon(Icons.light_mode_rounded, size: 16),
                        ),
                        ButtonSegment(
                          value: AppThemePreference.dark,
                          label: Text('Dark'),
                          icon: Icon(Icons.dark_mode_rounded, size: 16),
                        ),
                      ],
                      selected: {settings.themePreference},
                      onSelectionChanged: (selection) {
                        HapticFeedback.selectionClick();
                        notifier.setThemePreference(selection.first);
                      },
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Divider(),
                  const SizedBox(height: 14),
                  Text(
                    'Token Display Mode',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Choose whether budgets and the live notification emphasize time used or tokens left.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: tokens.textSecondary,
                        ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<BudgetDisplayMode>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(
                          value: BudgetDisplayMode.used,
                          label: Text('Time & % Used'),
                        ),
                        ButtonSegment(
                          value: BudgetDisplayMode.remaining,
                          label: Text('Tokens Remaining'),
                        ),
                      ],
                      selected: {settings.displayMode},
                      onSelectionChanged: (selection) {
                        HapticFeedback.selectionClick();
                        notifier.setDisplayMode(selection.first);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          _SectionLabel(label: 'Budget Cycle & Alerts'),
          const SizedBox(height: 8),
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Week Start Day',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: SegmentedButton<WeekStartDay>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(
                              value: WeekStartDay.monday,
                              label: Text('Monday'),
                            ),
                            ButtonSegment(
                              value: WeekStartDay.sunday,
                              label: Text('Sunday'),
                            ),
                          ],
                          selected: {settings.weekStartDay},
                          onSelectionChanged: (selection) {
                            HapticFeedback.selectionClick();
                            notifier.setWeekStartDay(selection.first);
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                SwitchListTile(
                  value: settings.alertsEnabled,
                  activeThumbColor: AppColors.emerald,
                  title: const Text(
                    'Budget Threshold Nudges',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    'Single subtle alert when hitting ${settings.warningThresholdPercent}% or ${settings.depletedThresholdPercent}%',
                  ),
                  onChanged: (value) {
                    HapticFeedback.selectionClick();
                    notifier.setAlertsEnabled(value);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _SectionLabel(label: 'Permissions & Reliability'),
          const SizedBox(height: 8),
          OnboardingPermissionsBanner(
            status: permissions,
            showWhenAllGranted: true,
          ),
          const SizedBox(height: 20),

          _SectionLabel(label: 'Local Persistence & Backup'),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.download_rounded,
                    color: AppColors.emerald,
                  ),
                  title: const Text(
                    'Export Local JSON Backup',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Save tracked apps, settings, and session history to a JSON file',
                  ),
                  trailing: _isBackingUp
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.chevron_right_rounded),
                  onTap: _exportJsonBackup,
                ),
                const Divider(),
                ListTile(
                  leading: const Icon(
                    Icons.upload_file_rounded,
                    color: AppColors.emerald,
                  ),
                  title: const Text(
                    'Import Local JSON Backup',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Restore budgets and usage logs from a previously exported file',
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: _importJsonBackup,
                ),
                const Divider(),
                ListTile(
                  enabled: false,
                  leading: Icon(
                    Icons.cloud_sync_outlined,
                    color: tokens.textSecondary,
                  ),
                  title: const Text(
                    'Cloud Sync (Supabase) — Coming Soon',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Schema is sync-ready with UUIDs, UTC timestamps & is_synced tracking',
                  ),
                  trailing: StatusPill(
                    label: 'Local-First',
                    color: tokens.textSecondary,
                    compact: true,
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

class _SectionLabel extends StatelessWidget {
  const _SectionLabel({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokenColors;
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Text(
        label.toUpperCase(),
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: tokens.textSecondary,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.9,
            ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:invobharat/providers/app_config_provider.dart';
import 'package:invobharat/providers/database_provider.dart';
import 'package:invobharat/services/backup_service.dart';

class MaterialBackupTab extends ConsumerStatefulWidget {
  final VoidCallback onRestoreCompleted;

  const MaterialBackupTab({super.key, required this.onRestoreCompleted});

  @override
  ConsumerState<MaterialBackupTab> createState() => _MaterialBackupTabState();
}

class _MaterialBackupTabState extends ConsumerState<MaterialBackupTab> {
  bool _isBackupLoading = false;
  bool _isRestoreLoading = false;

  @override
  Widget build(final BuildContext context) {
    final config = ref.watch(appConfigProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          const Icon(Icons.cloud_upload, size: 64, color: Colors.grey),
          const Gap(16),
          const Text(
            "Backup & Restore",
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const Gap(24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Auto Backup Schedule",
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const Gap(8),
                  const Text(
                    "Schedule automatic backups of your database to ensure your data is always safe.",
                    style: TextStyle(color: Colors.grey, fontSize: 13),
                  ),
                  const Gap(16),
                  SwitchListTile(
                    title: const Text("Enable Auto Backup"),
                    value: config.autoBackupEnabled,
                    onChanged: (final v) async {
                      await ref
                          .read(appConfigProvider.notifier)
                          .setAutoBackupEnabled(v);
                    },
                  ),
                  if (config.autoBackupEnabled) ...[
                    const Gap(8),
                    ListTile(
                      title: const Text("Frequency"),
                      trailing: DropdownButton<BackupFrequency>(
                        value: config.backupFrequency,
                        underline: const SizedBox(),
                        items: BackupFrequency.values
                            .where((final f) => f != BackupFrequency.none)
                            .map(
                              (final f) => DropdownMenuItem(
                                value: f,
                                child: Text(
                                  f.name[0].toUpperCase() + f.name.substring(1),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (final v) async {
                          if (v != null) {
                            await ref
                                .read(appConfigProvider.notifier)
                                .setBackupFrequency(v);
                          }
                        },
                      ),
                    ),
                    ListTile(
                      title: const Text("Preferred Time"),
                      trailing: TextButton(
                        onPressed: () async {
                          final timeParts = config.backupTime.split(':');
                          final initialTime = TimeOfDay(
                            hour: int.parse(timeParts[0]),
                            minute: int.parse(timeParts[1]),
                          );
                          final picked = await showTimePicker(
                            context: context,
                            initialTime: initialTime,
                          );
                          if (picked != null) {
                            final timeStr =
                                "${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}";
                            await ref
                                .read(appConfigProvider.notifier)
                                .setBackupTime(timeStr);
                          }
                        },
                        child: Text(config.backupTime),
                      ),
                    ),
                    if (config.lastAutoBackup != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16.0),
                        child: Text(
                          "Last Auto Backup: ${DateFormat('dd MMM yyyy, hh:mm a').format(config.lastAutoBackup!)}",
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
          const Gap(24),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isBackupLoading
                      ? null
                      : () async {
                          setState(() => _isBackupLoading = true);
                          try {
                            final msg = await BackupService(
                              db: ref.read(databaseProvider),
                            ).exportFullBackup();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(
                              context,
                            ).showSnackBar(SnackBar(content: Text(msg)));
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text("Export Failed: $e")),
                            );
                          } finally {
                            if (mounted) {
                              setState(() => _isBackupLoading = false);
                            }
                          }
                        },
                  icon: _isBackupLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download),
                  label: const Text("Export ZIP"),
                ),
              ),
              const Gap(16),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _isRestoreLoading
                      ? null
                      : () async {
                          final confirmed = await showDialog<bool>(
                            context: context,
                            builder: (final context) => AlertDialog(
                              title: const Text("Restore Backup"),
                              content: const Text(
                                "Restoring a backup will overwrite your current business profiles, clients, invoices, and media files. This action cannot be undone.\n\nAre you sure you want to proceed?",
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pop(context, false),
                                  child: const Text("Cancel"),
                                ),
                                FilledButton(
                                  onPressed: () => Navigator.pop(context, true),
                                  child: const Text("Restore Data"),
                                ),
                              ],
                            ),
                          );

                          if (confirmed != true) return;

                          setState(() => _isRestoreLoading = true);
                          try {
                            final result = await BackupService(
                              db: ref.read(databaseProvider),
                            ).restoreFullBackup();
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(
                              context,
                            ).showSnackBar(SnackBar(content: Text(result)));
                            widget.onRestoreCompleted();
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text("Restore Failed: $e")),
                            );
                          } finally {
                            if (mounted) {
                              setState(() => _isRestoreLoading = false);
                            }
                          }
                        },
                  icon: _isRestoreLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.upload),
                  label: const Text("Restore ZIP"),
                ),
              ),
            ],
          ),
          const Gap(24),
          Card(
            elevation: 0,
            shape: RoundedRectangleBorder(
              side: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.bug_report,
                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                ),
              ),
              title: const Text(
                "System Diagnostics & Logs",
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              subtitle: const Text(
                "Inspect live app logs, Riverpod state updates, and error traces with Talker UI",
              ),
              trailing: FilledButton.icon(
                onPressed: () => context.push('/logs'),
                icon: const Icon(Icons.receipt_long, size: 18),
                label: const Text("View Logs"),
              ),
            ),
          ),
          const Gap(16),
          const Text(
            "Supports backing up all profiles and invoices.",
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/services/cloud_sync_service.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/routing/editorial_page_route.dart';
import '../../../../core/widgets/editorial_badge.dart';
import '../../../../core/widgets/skeleton_loader.dart';
import 'devices_screen.dart';
import 'markdown_export_helper.dart';

class CloudSyncScreen extends ConsumerStatefulWidget {
  const CloudSyncScreen({super.key});

  @override
  ConsumerState<CloudSyncScreen> createState() => _CloudSyncScreenState();
}

class _CloudSyncScreenState extends ConsumerState<CloudSyncScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(cloudSyncProvider.notifier).refreshStatus();
    });
  }

  String _formatLastSync(String? timeStr) {
    if (timeStr == null || timeStr.isEmpty) return 'Never';
    try {
      final dt = DateTime.parse(timeStr).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inSeconds < 60) return 'Just now';
      if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
      if (diff.inHours < 24 && dt.day == now.day) {
        final hour = dt.hour.toString().padLeft(2, '0');
        final min = dt.minute.toString().padLeft(2, '0');
        return 'Today, $hour:$min';
      }
      return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return timeStr.contains('T') ? timeStr.split('T').first : timeStr;
    }
  }

  Future<void> _handleToggleSync(bool val) async {
    HapticFeedback.selectionClick();
    final colors = AppColors.of(context);
    if (val) {
      // Explain upload before enabling
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: colors.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Enable Cloud Sync?'),
          content: const Text(
            'Your existing and future text notes will synchronize encrypted across your devices. Voice recordings, meeting audio, and scanned documents remain strictly on your local device.\n\nWould you like to begin synchronization now?',
            style: TextStyle(fontSize: 13, height: 1.4),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.accent,
                foregroundColor: Colors.white,
              ),
              child: const Text('Enable & Sync'),
            ),
          ],
        ),
      );

      if (confirmed == true) {
        await ref.read(cloudSyncProvider.notifier).enableSync(ref: ref);
      }
    } else {
      await ref.read(cloudSyncProvider.notifier).disableSync();
    }
  }



  Future<void> _handleDeleteCloudData() async {
    HapticFeedback.mediumImpact();
    final colors = AppColors.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: colors.danger, size: 24),
            const SizedBox(width: 8),
            const Text('Delete Cloud Notes?'),
          ],
        ),
        content: const Text(
          'This will permanently delete your notes from cloud servers. Local notes currently on this device will NOT be deleted, but other devices will no longer synchronize with this data.\n\nThis action cannot be undone.',
          style: TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: colors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete Cloud Data'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final success = await ref.read(cloudSyncProvider.notifier).deleteCloudData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success
                ? 'All cloud note data has been deleted. Local notes remain safe on this device.'
                : 'Failed to delete cloud data. Please check connection.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final syncState = ref.watch(cloudSyncProvider);
    final isPro = ref.watch(isProProvider);
    final localNotes = ref.watch(notesProvider);

    final usedKb = (syncState.storageUsedBytes / 1024).toStringAsFixed(1);
    final quotaMb = (syncState.storageQuotaBytes / (1024 * 1024)).toStringAsFixed(0);
    final progress = syncState.storageQuotaBytes > 0
        ? (syncState.storageUsedBytes / syncState.storageQuotaBytes).clamp(0.0, 1.0)
        : 0.0;

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        title: const Text('Cloud Sync & Storage', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        children: [
          // 1. Master Toggle Bento Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: colors.borderHighlight,
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: colors.accentMuted,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(Icons.cloud_sync_rounded, color: colors.accent, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text('Automatic Cloud Sync', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: colors.textPrimary)),
                                const SizedBox(width: 8),
                                EditorialBadge(
                                  label: 'PRO',
                                  color: isPro ? colors.accent : colors.textMuted,
                                  compact: true,
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              syncState.cloudSyncEnabled ? 'Active & Synchronizing' : 'Sync is paused',
                              style: TextStyle(
                                fontSize: 12,
                                color: syncState.cloudSyncEnabled
                                    ? colors.success
                                    : colors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    Switch(
                      value: syncState.cloudSyncEnabled,
                      onChanged: _handleToggleSync,
                      activeThumbColor: colors.accent,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.surfaceElevated,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.security_rounded, size: 16, color: colors.accent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Text notes only. Audio memos, voice notes, meeting recordings, scanned images, and media files are strictly local to your device and are never uploaded.',
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.4,
                            color: colors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 2. Status & Manual Sync Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: colors.border,
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Synchronization Status', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: colors.textPrimary)),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Last Synced', style: TextStyle(fontSize: 13, color: colors.textSecondary)),
                    Text(
                      _formatLastSync(syncState.lastSyncTime),
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: colors.textPrimary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Pending Changes', style: TextStyle(fontSize: 13, color: colors.textSecondary)),
                    Text(
                      '${syncState.pendingCount} items',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                        color: syncState.pendingCount > 0 ? colors.warning : colors.textPrimary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Local edits are always saved on your device first and queued safely until your next sync.',
                  style: TextStyle(fontSize: 11, height: 1.35, color: colors.textMuted),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: (!syncState.cloudSyncEnabled || syncState.isSyncing)
                        ? null
                        : () {
                            HapticFeedback.lightImpact();
                            ref.read(cloudSyncProvider.notifier).syncNow(ref: ref);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: colors.accent,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: colors.surfaceElevated,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: syncState.isSyncing
                        ? const SkeletonBox(width: 16, height: 16, borderRadius: 8)
                        : const Icon(Icons.sync_rounded, size: 18),
                    label: Text(syncState.isSyncing ? 'Syncing Notes...' : 'Sync Now', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 3. Cloud Storage Usage Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: colors.border,
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Text Storage Quota', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: colors.textPrimary)),
                    Text('$usedKb KB of $quotaMb MB', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: colors.accent)),
                  ],
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    backgroundColor: colors.surfaceElevated,
                    valueColor: AlwaysStoppedAnimation<Color>(colors.accent),
                    minHeight: 6,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Text notes consume very little space. A 25 MB quota holds approximately 12,000 full-length text documents.',
                  style: TextStyle(fontSize: 11, color: colors.textMuted),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 4. Retention Policy Explainer Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: colors.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: colors.border,
                width: 0.8,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Cloud Retention & Protection Policy', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: colors.textPrimary)),
                const SizedBox(height: 10),
                _buildRetentionItem(
                  icon: Icons.check_circle_outline_rounded,
                  title: 'Active Pro Subscription',
                  description: 'Retained continuously while your subscription is active.',
                  colors: colors,
                ),
                const SizedBox(height: 10),
                _buildRetentionItem(
                  icon: Icons.timer_outlined,
                  title: 'If Sync is Turned Off',
                  description: 'Cloud copies are preserved for 90 days. Local notes are never deleted.',
                  colors: colors,
                ),
                const SizedBox(height: 10),
                _buildRetentionItem(
                  icon: Icons.history_rounded,
                  title: 'If Subscription Expires',
                  description: '30-day grace period plus 60-day recovery window (90 days total) before server removal.',
                  colors: colors,
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // 5. Account Actions: Devices, Export, and Delete Cloud Data
          Material(
            color: colors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(
                color: colors.border,
                width: 0.8,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  ListTile(
                    leading: Icon(Icons.devices_rounded, color: colors.accent, size: 22),
                    title: const Text('Devices & Sessions', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: const Text('Review authorized hardware and revoke access', style: TextStyle(fontSize: 12)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () {
                      Navigator.push(context, EditorialPageRoute(builder: (_) => const DevicesScreen()));
                    },
                  ),
                  Divider(color: colors.border, height: 1),
                  ListTile(
                    leading: Icon(Icons.file_download_outlined, color: colors.success, size: 22),
                    title: const Text('Export Local Notes (JSON Backup)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: const Text('Available for Free & Pro accounts for local data sovereignty', style: TextStyle(fontSize: 12)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => ref.read(cloudSyncProvider.notifier).exportNotes(localNotes),
                  ),
                  Divider(color: colors.border, height: 1),
                  ListTile(
                    leading: Icon(Icons.description_outlined, color: colors.accent, size: 22),
                    title: const Text('Export All Notes (.md)', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                    subtitle: const Text('Plain-text Markdown bundle with zero lock-in', style: TextStyle(fontSize: 12)),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => exportAllNotesAsMarkdown(context, localNotes),
                  ),
                  Divider(color: colors.border, height: 1),
                  ListTile(
                    leading: Icon(Icons.delete_sweep_rounded, color: colors.danger, size: 22),
                    title: Text('Delete Cloud Data', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: colors.danger)),
                    subtitle: const Text('Purges server copies only; preserves notes on this device', style: TextStyle(fontSize: 12)),
                    onTap: _handleDeleteCloudData,
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildRetentionItem({
    required IconData icon,
    required String title,
    required String description,
    required AppColorPalette colors,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: colors.accent),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, color: colors.textPrimary)),
              const SizedBox(height: 1),
              Text(
                description,
                style: TextStyle(fontSize: 11, color: colors.textSecondary),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

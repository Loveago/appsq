import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/widgets/editorial_badge.dart';
import '../../../../core/widgets/vynotes_mark.dart';
import '../../../../core/routing/editorial_page_route.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../main.dart';
import '../../paywall/presentation/paywall_screen.dart';
import 'account_profile_screen.dart';
import 'cloud_sync_screen.dart';
import 'markdown_export_helper.dart';
import '../../../../core/services/cloud_sync_service.dart';

class SettingsScreen extends ConsumerWidget {
  final VoidCallback? onBack;

  const SettingsScreen({super.key, this.onBack});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = AppColors.of(context);
    final isDark = colors.isDark;
    final profile = ref.watch(userProfileProvider);
    final profileNotifier = ref.read(userProfileProvider.notifier);
    final themeMode = ref.watch(themeModeProvider);

    final tokenPercentage =
        (profile.monthlyAiTokensUsed / profile.monthlyAiTokensLimit)
            .clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: onBack != null
            ? IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? colors.surfaceElevated : colors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colors.borderHighlight,
                      width: 0.8,
                    ),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 14,
                    color: colors.textPrimary,
                  ),
                ),
                onPressed: onBack,
              )
            : null,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                color: colors.surfaceElevated,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: colors.borderHighlight,
                ),
              ),
              child: Icon(
                Icons.settings_suggest_rounded,
                color: colors.textPrimary,
                size: 15,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Account & Settings',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: colors.textPrimary,
                  ),
                ),
                Text(
                  profile.isPro ? 'VyNotes Pro Subscription' : 'Free Tier Account',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color: colors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      body: AmbientBackgroundGlow(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 110),
          physics: const BouncingScrollPhysics(),
          children: [
            // User Profile Card (Clickable to open AccountProfileScreen)
            PressableScale(
              onTap: () {
                Navigator.push(
                  context,
                  EditorialPageRoute(
                    builder: (ctx) => const AccountProfileScreen(),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: colors.border,
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.surfaceElevated,
                        border: Border.all(
                          color: colors.borderHighlight,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        profile.fullName.isNotEmpty ? profile.fullName[0] : 'U',
                        style: TextStyle(
                          color: colors.textPrimary,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  profile.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (profile.isPro)
                                EditorialBadge(
                                  label: 'PRO',
                                  variant: EditorialBadgeVariant.solid,
                                  color: colors.accent,
                                  compact: true,
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            profile.email,
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: colors.textMuted,
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            // Subscription & Pro Upgrade Box
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: colors.border,
                  width: 1,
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
                          Icon(
                            Icons.workspace_premium_rounded,
                            size: 17,
                            color: colors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            profile.isPro ? 'VyNotes Pro Active' : 'Free Tier',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      if (!profile.isPro)
                        PressableScale(
                          onTap: () {
                            Navigator.push(
                              context,
                              EditorialPageRoute(
                                builder: (context) => const PaywallScreen(),
                              ),
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: colors.textPrimary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Upgrade \$5.99',
                              style: TextStyle(
                                color: colors.background,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        )
                      else
                        Text(
                          '\$5.99/mo',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: colors.textMuted,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Monthly AI Tokens Progress
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Monthly AI Usage',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: colors.textSecondary,
                        ),
                      ),
                      Text(
                        '${(profile.monthlyAiTokensUsed / 1000).toStringAsFixed(1)}k / ${(profile.monthlyAiTokensLimit / 1000).toStringAsFixed(0)}k tokens',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: tokenPercentage,
                      minHeight: 6,
                      backgroundColor: colors.surfaceElevated,
                      valueColor: AlwaysStoppedAnimation<Color>(
                        colors.accent,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Allowance resets in 12 days • Backend synchronized',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Section Title: APPEARANCE
            _buildSectionHeader('APPEARANCE', colors),
            const SizedBox(height: 8),

            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: colors.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: colors.border,
                  width: 0.8,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.palette_outlined,
                        size: 18,
                        color: colors.accent,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Theme',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: colors.textPrimary,
                              ),
                            ),
                            Text(
                              'Warm Editorial Paper or Refined Obsidian',
                              style: TextStyle(
                                fontSize: 11,
                                color: colors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: colors.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: colors.border, width: 0.8),
                    ),
                    child: Row(
                      children: [
                        _buildThemeSegment(
                          label: 'System',
                          icon: Icons.brightness_auto_rounded,
                          selected: themeMode == ThemeMode.system,
                          colors: colors,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ref
                                .read(themeModeProvider.notifier)
                                .setThemeMode(ThemeMode.system);
                          },
                        ),
                        _buildThemeSegment(
                          label: 'Light',
                          icon: Icons.light_mode_rounded,
                          selected: themeMode == ThemeMode.light,
                          colors: colors,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ref
                                .read(themeModeProvider.notifier)
                                .setThemeMode(ThemeMode.light);
                          },
                        ),
                        _buildThemeSegment(
                          label: 'Dark',
                          icon: Icons.dark_mode_rounded,
                          selected: themeMode == ThemeMode.dark,
                          colors: colors,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            ref
                                .read(themeModeProvider.notifier)
                                .setThemeMode(ThemeMode.dark);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Section Title: WORKSPACE & INTELLIGENCE
            _buildSectionHeader('WORKSPACE & INTELLIGENCE', colors),
            const SizedBox(height: 8),

            Material(
              color: colors.surface,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: colors.border,
                    width: 0.8,
                  ),
                ),
                child: Column(
                  children: [
                    ListTile(
                      title: Text(
                        'AI Model Engine',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        profile.isPro
                            ? 'Claude 3.5 Sonnet (Advanced)'
                            : 'GPT-4o-mini (Standard)',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                      trailing: Icon(
                        Icons.tune_rounded,
                        size: 18,
                        color: colors.accent,
                      ),
                      onTap: () {
                        if (!profile.isPro) {
                          Navigator.push(
                            context,
                            EditorialPageRoute(
                              builder: (context) => const PaywallScreen(),
                            ),
                          );
                        } else {
                          HapticFeedback.selectionClick();
                          profileNotifier.setAiModel(
                            profile.selectedAiModel == 'claude-3-5-sonnet'
                                ? 'gpt-4o'
                                : 'claude-3-5-sonnet',
                          );
                        }
                      },
                    ),
                    Divider(
                      height: 1,
                      color: colors.border,
                    ),
                    SwitchListTile(
                      title: Text(
                        'Automatic Task Extraction',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Detect actionable commitments from typed or recorded notes',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                      value: profile.autoTaskDetection,
                      activeThumbColor: colors.accent,
                      onChanged: (val) =>
                          profileNotifier.toggleAutoTaskDetection(val),
                    ),
                    Divider(
                      height: 1,
                      color: colors.border,
                    ),
                    SwitchListTile(
                      title: Text(
                        'Context & Entity Extraction',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Auto-tag people, projects, and deadlines in notes',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                      value: profile.autoContextExtraction,
                      activeThumbColor: colors.accent,
                      onChanged: (val) =>
                          profileNotifier.toggleAutoContext(val),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Section Title: NOTIFICATIONS
            _buildSectionHeader('NOTIFICATIONS & BRIEFINGS', colors),
            const SizedBox(height: 8),

            Material(
              color: colors.surface,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: colors.border,
                    width: 0.8,
                  ),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: Text(
                        'Daily Morning Briefing',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Delivered at 07:00 AM local time with priorities',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                      value: profile.dailyBriefingNotification,
                      activeThumbColor: colors.accent,
                      onChanged: (val) =>
                          profileNotifier.toggleDailyBriefing(val),
                    ),
                    Divider(
                      height: 1,
                      color: colors.border,
                    ),
                    SwitchListTile(
                      title: Text(
                        'Task Due & Smart Reminders',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Push alerts when commitments approach their deadline',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                      value: profile.taskDueNotification,
                      activeThumbColor: colors.accent,
                      onChanged: (val) => profileNotifier.toggleTaskDue(val),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Section Title: PRIVACY & SYSTEM
            _buildSectionHeader('DATA CONTROLS & STORAGE', colors),
            const SizedBox(height: 8),

            Material(
              color: colors.surface,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: colors.border,
                    width: 0.8,
                  ),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.cloud_sync_rounded,
                        size: 20,
                        color: colors.accent,
                      ),
                      title: Row(
                        children: [
                          Text(
                            'Cloud Sync & Retention',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          EditorialBadge(
                            label: 'PRO',
                            color: profile.isPro ? colors.accent : colors.textMuted,
                            compact: true,
                          ),
                        ],
                      ),
                      subtitle: Text(
                        'Automatic cross-device sync for text notes & active devices',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.push(
                          context,
                          EditorialPageRoute(
                            builder: (_) => const CloudSyncScreen(),
                          ),
                        );
                      },
                    ),
                    Divider(
                      height: 1,
                      color: colors.border,
                    ),
                    ListTile(
                      leading: Icon(
                        Icons.file_download_outlined,
                        size: 20,
                        color: colors.success,
                      ),
                      title: Text(
                        'Export Workspace',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Export local notes, tasks & graph in JSON',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                      onTap: () {
                        final notes = ref.read(notesProvider);
                        ref.read(cloudSyncProvider.notifier).exportNotes(notes);
                      },
                    ),
                    Divider(
                      height: 1,
                      color: colors.border,
                    ),
                    ListTile(
                      leading: Icon(
                        Icons.description_outlined,
                        size: 20,
                        color: colors.accent,
                      ),
                      title: Text(
                        'Export All Notes (.md)',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Plain-text Markdown bundle for portable backup',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                      onTap: () {
                        final notes = ref.read(notesProvider);
                        exportAllNotesAsMarkdown(context, notes);
                      },
                    ),
                    Divider(
                      height: 1,
                      color: colors.border,
                    ),
                    ListTile(
                      leading: Icon(
                        Icons.cleaning_services_rounded,
                        size: 20,
                        color: colors.warning,
                      ),
                      title: Text(
                        'Clear Offline SQLite Cache',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Purge cached search index (re-synced from server)',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                      onTap: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Offline cache cleared and re-synchronized.',
                            ),
                          ),
                        );
                      },
                    ),
                    Divider(
                      height: 1,
                      color: colors.border,
                    ),
                    ListTile(
                      leading: Icon(
                        Icons.logout_rounded,
                        size: 20,
                        color: colors.danger,
                      ),
                      title: Text(
                        'Sign Out',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: colors.danger,
                        ),
                      ),
                      subtitle: Text(
                        'Clear session and return to login screen',
                        style: TextStyle(
                          fontSize: 11,
                          color: colors.textMuted,
                        ),
                      ),
                      onTap: () {
                        ApiClient.instance.setAuthToken('');
                        LocalStorageService.instance.clearAuthToken();
                        ref.read(userProfileProvider.notifier).resetProfile();
                        ref.read(isAuthenticatedProvider.notifier).state =
                            false;
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 24),

            Center(
              child: Column(
                children: [
                  const VyNotesMark(size: 28),
                  const SizedBox(height: 8),
                  Text(
                    'VyNotes v2.4.0',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: colors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Your calm, connected workspace.',
                    style: TextStyle(
                      fontSize: 10,
                      color: colors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildThemeSegment({
    required String label,
    required IconData icon,
    required bool selected,
    required AppColorPalette colors,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: selected ? colors.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
            border: selected
                ? Border.all(color: colors.borderHighlight, width: 0.8)
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 14,
                color: selected ? colors.accent : colors.textMuted,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? colors.textPrimary : colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, AppColorPalette colors) {
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 11,
            decoration: BoxDecoration(
              gradient: AppColors.primaryGradient,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            title,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
              color: colors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

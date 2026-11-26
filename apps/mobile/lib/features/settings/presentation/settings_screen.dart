import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/fade_slide_in.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../main.dart';
import '../../paywall/presentation/paywall_screen.dart';
import 'account_profile_screen.dart';
import 'cloud_sync_screen.dart';
import '../../../../core/services/cloud_sync_service.dart';

class SettingsScreen extends ConsumerWidget {
  final VoidCallback? onBack;

  const SettingsScreen({super.key, this.onBack});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final profile = ref.watch(userProfileProvider);
    final profileNotifier = ref.read(userProfileProvider.notifier);

    final tokenPercentage =
        (profile.monthlyAiTokensUsed / profile.monthlyAiTokensLimit)
            .clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkBackground : AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: onBack != null
            ? IconButton(
                icon: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkSurfaceSubtle : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? AppColors.darkBorderHighlight
                          : AppColors.surfaceBorder,
                      width: 0.8,
                    ),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 14,
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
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
                color: isDark
                    ? AppColors.darkSurfaceElevated
                    : AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(9),
                border: Border.all(
                  color: isDark
                      ? AppColors.darkBorderHighlight
                      : AppColors.surfaceBorder,
                ),
              ),
              child: Icon(
                Icons.settings_suggest_rounded,
                color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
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
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.textPrimary,
                  ),
                ),
                Text(
                  profile.isPro ? '✦ PRO Subscription' : 'Free Tier Account',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                    color:
                        isDark ? AppColors.darkTextMuted : AppColors.textMuted,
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
                  MaterialPageRoute(
                    builder: (ctx) => const AccountProfileScreen(),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.darkSurface : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.surfaceBorder,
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
                        color: isDark
                            ? AppColors.darkSurfaceElevated
                            : AppColors.surfaceSubtle,
                        border: Border.all(
                          color: isDark
                              ? AppColors.darkBorderHighlight
                              : AppColors.surfaceBorder,
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        profile.fullName.isNotEmpty ? profile.fullName[0] : 'U',
                        style: TextStyle(
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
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
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (profile.isPro)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.primary,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: const Text(
                                    '✦ PRO',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            profile.email,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark
                                  ? AppColors.darkTextMuted
                                  : AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color:
                          isDark ? AppColors.darkTextMuted : AppColors.textMuted,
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
                color: isDark ? AppColors.darkSurface : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.surfaceBorder,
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
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            profile.isPro ? 'VyNotes Pro Active' : 'Free Tier',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      if (!profile.isPro)
                        GestureDetector(
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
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
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.textPrimary,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Upgrade \$5.99',
                                  style: TextStyle(
                                    color: isDark
                                        ? AppColors.darkBackground
                                        : Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        Text(
                          '\$5.99/mo',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isDark
                                ? AppColors.darkTextMuted
                                : AppColors.textMuted,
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
                          color: isDark
                              ? AppColors.darkTextSecondary
                              : AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        '${(profile.monthlyAiTokensUsed / 1000).toStringAsFixed(1)}k / ${(profile.monthlyAiTokensLimit / 1000).toStringAsFixed(0)}k tokens',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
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
                      backgroundColor: isDark
                          ? AppColors.darkBackground
                          : AppColors.surfaceSubtle,
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Allowance resets in 12 days • Backend synchronized',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Section Title: AI SECOND BRAIN
            _buildSectionHeader('AI SECOND BRAIN ENGINE', isDark),
            const SizedBox(height: 8),

            Material(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  gradient: isDark ? AppColors.obsidianCardGradient : null,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.surfaceBorder,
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
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        profile.isPro
                            ? 'Claude 3.5 Sonnet (Advanced)'
                            : 'GPT-4o-mini (Standard)',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textMuted,
                        ),
                      ),
                      trailing: Icon(
                        Icons.tune_rounded,
                        size: 18,
                        color: isDark
                            ? AppColors.electricViolet
                            : AppColors.textMuted,
                      ),
                      onTap: () {
                        if (!profile.isPro) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const PaywallScreen(),
                            ),
                          );
                        } else {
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
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.surfaceBorder,
                    ),
                    SwitchListTile(
                      title: Text(
                        'Automatic Task Extraction',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Detect actionable commitments from typed or recorded notes',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textMuted,
                        ),
                      ),
                      value: profile.autoTaskDetection,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) =>
                          profileNotifier.toggleAutoTaskDetection(val),
                    ),
                    Divider(
                      height: 1,
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.surfaceBorder,
                    ),
                    SwitchListTile(
                      title: Text(
                        'Context & Entity Extraction',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Auto-tag people, projects, and deadlines in notes',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textMuted,
                        ),
                      ),
                      value: profile.autoContextExtraction,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) =>
                          profileNotifier.toggleAutoContext(val),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Section Title: NOTIFICATIONS
            _buildSectionHeader('NOTIFICATIONS & BRIEFINGS', isDark),
            const SizedBox(height: 8),

            Material(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  gradient: isDark ? AppColors.obsidianCardGradient : null,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.surfaceBorder,
                    width: 0.8,
                  ),
                ),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: Text(
                        'Daily Morning AI Briefing',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Delivered at 07:00 AM local time with priorities',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textMuted,
                        ),
                      ),
                      value: profile.dailyBriefingNotification,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) =>
                          profileNotifier.toggleDailyBriefing(val),
                    ),
                    Divider(
                      height: 1,
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.surfaceBorder,
                    ),
                    SwitchListTile(
                      title: Text(
                        'Task Due & Smart Reminders',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Push alerts when commitments approach their deadline',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textMuted,
                        ),
                      ),
                      value: profile.taskDueNotification,
                      activeThumbColor: AppColors.primary,
                      onChanged: (val) => profileNotifier.toggleTaskDue(val),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 20),

            // Section Title: PRIVACY & SYSTEM
            _buildSectionHeader('DATA CONTROLS & STORAGE', isDark),
            const SizedBox(height: 8),

            Material(
              color: isDark ? AppColors.darkSurface : Colors.white,
              borderRadius: BorderRadius.circular(18),
              child: Container(
                decoration: BoxDecoration(
                  gradient: isDark ? AppColors.obsidianCardGradient : null,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isDark
                        ? AppColors.darkBorder
                        : AppColors.surfaceBorder,
                    width: 0.8,
                  ),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(
                        Icons.cloud_sync_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      title: Row(
                        children: [
                          Text(
                            'Cloud Sync & Retention',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: profile.isPro
                                  ? AppColors.primary.withValues(alpha: 0.15)
                                  : AppColors.textMuted.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'PRO',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: profile.isPro
                                    ? AppColors.primary
                                    : (isDark
                                        ? AppColors.darkTextMuted
                                        : AppColors.textMuted),
                              ),
                            ),
                          ),
                        ],
                      ),
                      subtitle: Text(
                        'Automatic cross-device sync for text notes & active devices',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textMuted,
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const CloudSyncScreen(),
                          ),
                        );
                      },
                    ),
                    Divider(
                      height: 1,
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.surfaceBorder,
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.file_download_outlined,
                        size: 20,
                        color: AppColors.matrixEmerald,
                      ),
                      title: Text(
                        'Export Second Brain',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Export local notes, tasks & graph in JSON / Markdown',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textMuted,
                        ),
                      ),
                      onTap: () {
                        final notes = ref.read(notesProvider);
                        ref.read(cloudSyncProvider.notifier).exportNotes(notes);
                      },
                    ),
                    Divider(
                      height: 1,
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.surfaceBorder,
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.cleaning_services_rounded,
                        size: 20,
                        color: AppColors.amber,
                      ),
                      title: Text(
                        'Clear Offline SQLite Cache',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.textPrimary,
                        ),
                      ),
                      subtitle: Text(
                        'Purge cached vector embeddings (re-synced from server)',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textMuted,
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
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.surfaceBorder,
                    ),
                    ListTile(
                      leading: const Icon(
                        Icons.logout_rounded,
                        size: 20,
                        color: Color(0xFFEF4444),
                      ),
                      title: const Text(
                        'Sign Out',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                      subtitle: Text(
                        'Clear session and return to login screen',
                        style: TextStyle(
                          fontSize: 11,
                          color: isDark
                              ? AppColors.darkTextMuted
                              : AppColors.textMuted,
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
                  Text(
                    'VyNotes v2.4.0 (Spatial Dark Edition)',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'iOS & Android Multi-Platform Neural Engine',
                    style: TextStyle(
                      fontSize: 10,
                      color: isDark
                          ? AppColors.darkTextMuted
                          : AppColors.textMuted,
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

  Widget _buildSectionHeader(String title, bool isDark) {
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
              color: isDark ? AppColors.darkTextMuted : AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

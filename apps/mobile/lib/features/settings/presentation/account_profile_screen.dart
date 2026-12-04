import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/providers/app_state_providers.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/routing/editorial_page_route.dart';
import '../../../../core/storage/local_storage_service.dart';
import '../../../../core/widgets/editorial_badge.dart';
import '../../../../core/widgets/skeleton_loader.dart';
import '../../../../main.dart';
import '../../paywall/presentation/paywall_screen.dart';

class AccountProfileScreen extends ConsumerStatefulWidget {
  const AccountProfileScreen({super.key});

  @override
  ConsumerState<AccountProfileScreen> createState() => _AccountProfileScreenState();
}

class _AccountProfileScreenState extends ConsumerState<AccountProfileScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _profileData;
  Map<String, dynamic>? _entitlementsData;

  @override
  void initState() {
    super.initState();
    _fetchAccountData();
  }

  Future<void> _fetchAccountData() async {
    setState(() => _isLoading = true);
    try {
      final profile = await ApiClient.instance.getProfile();
      final entitlements = await ApiClient.instance.getEntitlements();
      if (mounted) {
        ref.read(userProfileProvider.notifier).syncFromEntitlements(entitlements);
        setState(() {
          _profileData = profile;
          _entitlementsData = entitlements;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _editName() async {
    final currentName = _profileData?['fullName'] ?? ref.read(userProfileProvider).fullName;
    final controller = TextEditingController(text: currentName);
    final colors = AppColors.of(context);

    final newName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Update Full Name', style: TextStyle(color: colors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: controller,
          style: TextStyle(color: colors.textPrimary),
          decoration: InputDecoration(
            hintText: 'Enter your name',
            hintStyle: TextStyle(color: colors.textMuted),
            filled: true,
            fillColor: colors.surfaceElevated,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: colors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: colors.accent),
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('Save', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (newName != null && newName.isNotEmpty && mounted) {
      try {
        await ApiClient.instance.updateProfile(fullName: newName);
        ref.read(userProfileProvider.notifier).updateName(newName);
        _fetchAccountData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Name updated successfully')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to update name: $e'), backgroundColor: colors.danger),
          );
        }
      }
    }
  }

  Future<void> _changeEmail() async {
    final emailController = TextEditingController();
    final passController = TextEditingController();
    final colors = AppColors.of(context);

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Change Email Address', style: TextStyle(color: colors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: emailController,
              keyboardType: TextInputType.emailAddress,
              style: TextStyle(color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: 'New Email Address',
                hintStyle: TextStyle(color: colors.textMuted),
                filled: true,
                fillColor: colors.surfaceElevated,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passController,
              obscureText: true,
              style: TextStyle(color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Current Password',
                hintStyle: TextStyle(color: colors.textMuted),
                filled: true,
                fillColor: colors.surfaceElevated,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: colors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: colors.accent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Update Email', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (result == true && mounted) {
      try {
        await ApiClient.instance.updateEmail(
          newEmail: emailController.text.trim(),
          password: passController.text,
        );
        ref.read(userProfileProvider.notifier).updateEmail(emailController.text.trim());
        _fetchAccountData();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Email updated successfully')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: colors.danger),
          );
        }
      }
    }
  }

  Future<void> _changePassword() async {
    final curPassController = TextEditingController();
    final newPassController = TextEditingController();
    final colors = AppColors.of(context);

    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Change Password', style: TextStyle(color: colors.textPrimary, fontSize: 16, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: curPassController,
              obscureText: true,
              style: TextStyle(color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Current Password',
                hintStyle: TextStyle(color: colors.textMuted),
                filled: true,
                fillColor: colors.surfaceElevated,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newPassController,
              obscureText: true,
              style: TextStyle(color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: 'New Password (min 8 characters)',
                hintStyle: TextStyle(color: colors.textMuted),
                filled: true,
                fillColor: colors.surfaceElevated,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: colors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: colors.accent),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save Password', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (result == true && mounted) {
      try {
        await ApiClient.instance.updatePassword(
          currentPassword: curPassController.text,
          newPassword: newPassController.text,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Password updated successfully')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: colors.danger),
          );
        }
      }
    }
  }

  Future<void> _startTrial() async {
    final colors = AppColors.of(context);
    try {
      final res = await ApiClient.instance.startFreeTrial();
      if (res.containsKey('plan') || res.containsKey('limits')) {
        ref.read(userProfileProvider.notifier).syncFromEntitlements(res);
      }
      await _fetchAccountData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('7-Day VyNotes Pro Trial Activated!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not activate trial: $e'), backgroundColor: colors.danger),
        );
      }
    }
  }

  Future<void> _deleteAccount() async {
    HapticFeedback.mediumImpact();
    final passController = TextEditingController();
    final colors = AppColors.of(context);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: colors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Delete Account', style: TextStyle(color: colors.danger, fontSize: 16, fontWeight: FontWeight.w700)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'This action is irreversible. All your notes, audio transcripts, meetings, and assistant conversations will be permanently deleted.',
              style: TextStyle(color: colors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: passController,
              obscureText: true,
              style: TextStyle(color: colors.textPrimary),
              decoration: InputDecoration(
                hintText: 'Enter password to confirm',
                hintStyle: TextStyle(color: colors.textMuted),
                filled: true,
                fillColor: colors.surfaceElevated,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: colors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: colors.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Permanently Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final success = await ApiClient.instance.deleteAccount(passController.text);
        if (success && mounted) {
          LocalStorageService.instance.clearAuthToken();
          ref.read(userProfileProvider.notifier).resetProfile();
          ref.read(isAuthenticatedProvider.notifier).state = false;
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete account: $e'), backgroundColor: colors.danger),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider);

    final fullName = _profileData?['fullName'] ?? profile.fullName;
    final email = _profileData?['email'] ?? profile.email;
    final plan = _entitlementsData?['plan'] ?? (_profileData?['plan'] ?? (profile.isPro ? 'PRO' : 'FREE'));
    final isPro = plan == 'PRO';
    final isTrial = plan == 'TRIAL' || (_entitlementsData?['isTrialActive'] == true) || (_entitlementsData?['trial']?['active'] == true);
    final isExpired = plan == 'EXPIRED' || _entitlementsData?['subscriptionStatus'] == 'EXPIRED';

    final trialDays = _entitlementsData?['trialDaysRemaining'] ??
        _entitlementsData?['trial']?['daysRemaining'] ??
        0;

    final subDays = _entitlementsData?['subscriptionDaysRemaining'] ??
        _entitlementsData?['subscription']?['daysRemaining'] ??
        _entitlementsData?['daysRemaining'] ??
        0;

    final expiresAtStr = _entitlementsData?['expiresAt']?.toString() ??
        _entitlementsData?['subscription']?['expiresAt']?.toString() ??
        _entitlementsData?['trial']?['endsAt']?.toString();

    final usage = _entitlementsData?['usage'] as Map<String, dynamic>?;
    final limits = _entitlementsData?['limits'] as Map<String, dynamic>?;

    int safeInt(dynamic val, [int fallback = 0]) {
      if (val is int) return val;
      if (val is num) return val.toInt();
      if (val is String) return int.tryParse(val) ?? fallback;
      if (val is Map) {
        final sub = val['used'] ?? val['limit'] ?? val['value'];
        if (sub is num) return sub.toInt();
        if (sub is String) return int.tryParse(sub) ?? fallback;
      }
      return fallback;
    }

    final aiUsed = safeInt(usage?['aiTokens'] ?? usage?['aiMessages'], 0);
    final aiLimit = safeInt(limits?['aiTokens'] ?? limits?['aiMessages'], isPro ? 1000000 : 10000);

    final audioUsed = safeInt(usage?['transcriptionMinutes'] ?? usage?['audioMinutes'], 0);
    final audioLimit = safeInt(limits?['transcriptionMinutes'] ?? limits?['audioMinutes'], isPro ? 300 : 30);

    final scanUsed = safeInt(usage?['documentScans'], 0);
    final scanLimit = safeInt(limits?['documentScans'], isPro ? 500 : 10);

    final colors = AppColors.of(context);
    return Scaffold(
      backgroundColor: colors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Account & Profile',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: colors.textPrimary,
          ),
        ),
      ),
      body: _isLoading
          ? const ShimmerListPlaceholder(itemCount: 4)
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 40),
              physics: const BouncingScrollPhysics(),
              children: [
                // Profile Avatar & Identity Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: colors.border,
                      width: 0.8,
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: AppColors.primaryGradient,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          fullName.isNotEmpty ? fullName[0].toUpperCase() : 'U',
                          style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        fullName.isNotEmpty ? fullName : 'VyNotes Member',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        email,
                        style: TextStyle(
                          fontSize: 12,
                          color: colors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: colors.border),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: Icon(Icons.edit_outlined, size: 14, color: colors.accent),
                            label: Text('Edit Name', style: TextStyle(fontSize: 12, color: colors.accent)),
                            onPressed: _editName,
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: colors.border),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: Icon(Icons.mail_outline_rounded, size: 14, color: colors.accent),
                            label: Text('Change Email', style: TextStyle(fontSize: 12, color: colors.accent)),
                            onPressed: _changeEmail,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Plan & Subscription Status Card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isPro
                          ? colors.accent.withValues(alpha: 0.4)
                          : colors.border,
                      width: isPro ? 1.2 : 0.8,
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
                                isPro ? Icons.workspace_premium_rounded : Icons.shield_outlined,
                                color: colors.accent,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                isPro
                                    ? 'VyNotes Pro'
                                    : (isTrial
                                        ? 'Free Trial Active'
                                        : (isExpired ? 'Subscription Expired' : 'Free Tier')),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: colors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                          if (isTrial)
                            EditorialBadge(
                              label: '$trialDays ${trialDays == 1 ? 'day' : 'days'} left',
                              color: colors.warning,
                              compact: true,
                            )
                          else if (isPro && subDays > 0)
                            EditorialBadge(
                              label: '$subDays ${subDays == 1 ? 'day' : 'days'} remaining',
                              color: colors.accent,
                              compact: true,
                            )
                          else if (isExpired)
                            EditorialBadge(
                              label: 'Expired',
                              color: colors.danger,
                              compact: true,
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        isPro
                            ? (expiresAtStr != null && expiresAtStr.length >= 10
                                ? 'Active Pro subscription • Valid until ${expiresAtStr.substring(0, 10)}. Unlimited workspace features.'
                                : 'You have unlimited access to all VyNotes Pro workspace features.')
                            : (isTrial
                                ? 'Your 7-day full access trial is currently running. Upgrade anytime to keep unlimited access.'
                                : (isExpired
                                    ? 'Your previous plan has expired. Upgrade anytime to restore Pro capabilities.'
                                    : 'Experience unlimited voice & meeting notes, fast OCR scanning, and instant semantic search.')),
                        style: TextStyle(fontSize: 12, color: colors.textSecondary, height: 1.4),
                      ),
                      const SizedBox(height: 14),
                      if (!isPro)
                        Row(
                          children: [
                            if (!isTrial)
                              Expanded(
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: colors.accent),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                  ),
                                  onPressed: _startTrial,
                                  child: Text('Start 7-Day Trial', style: TextStyle(fontSize: 12, color: colors.accent, fontWeight: FontWeight.w700)),
                                ),
                              ),
                            if (!isTrial) const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: colors.accent,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                onPressed: () {
                                  Navigator.push(context, EditorialPageRoute(builder: (ctx) => const PaywallScreen()));
                                },
                                child: const Text('Upgrade Pro \$5.99', style: TextStyle(fontSize: 12, color: Colors.white, fontWeight: FontWeight.w700)),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Authoritative Usage Limits Section
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    'AUTHORITATIVE USAGE & QUOTAS',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: colors.textMuted,
                    ),
                  ),
                ),

                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: colors.border,
                      width: 0.8,
                    ),
                  ),
                  child: Column(
                    children: [
                      _buildUsageRow('AI Tokens Allowance', aiUsed, aiLimit, colors),
                      Divider(height: 24, color: colors.border),
                      _buildUsageRow('Voice Transcription (Minutes)', audioUsed, audioLimit, colors),
                      Divider(height: 24, color: colors.border),
                      _buildUsageRow('Document Scans & OCR', scanUsed, scanLimit, colors),
                      Divider(height: 24, color: colors.border),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('Meeting Mode Notes', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: colors.textSecondary)),
                          EditorialBadge(
                            label: isPro ? 'Available' : 'Locked (Pro Only)',
                            icon: isPro ? Icons.check_circle_outline_rounded : Icons.lock_outline_rounded,
                            color: isPro ? colors.success : colors.textMuted,
                            compact: true,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Security & Credentials
                Padding(
                  padding: const EdgeInsets.only(left: 4, bottom: 8),
                  child: Text(
                    'SECURITY & DATA',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                      color: colors.textMuted,
                    ),
                  ),
                ),

                Material(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: colors.border,
                        width: 0.8,
                      ),
                    ),
                    child: Column(
                      children: [
                        ListTile(
                          leading: Icon(Icons.lock_reset_rounded, size: 20, color: colors.accent),
                          title: Text('Change Password', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.textPrimary)),
                          onTap: _changePassword,
                        ),
                        Divider(height: 1, color: colors.border),
                        ListTile(
                          leading: Icon(Icons.logout_rounded, size: 20, color: colors.warning),
                          title: Text('Sign Out', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.textPrimary)),
                          onTap: () {
                            ApiClient.instance.setAuthToken('');
                            LocalStorageService.instance.clearAuthToken();
                            ref.read(userProfileProvider.notifier).resetProfile();
                            ref.read(isAuthenticatedProvider.notifier).state = false;
                            Navigator.of(context).popUntil((route) => route.isFirst);
                          },
                        ),
                        Divider(height: 1, color: colors.border),
                        ListTile(
                          leading: Icon(Icons.delete_forever_rounded, size: 20, color: colors.danger),
                          title: Text('Delete Account', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: colors.danger)),
                          subtitle: Text('Permanently erase account and all workspace data', style: TextStyle(fontSize: 11, color: colors.textMuted)),
                          onTap: _deleteAccount,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildUsageRow(String label, int used, int limit, AppColorPalette colors) {
    final pct = limit > 0 ? (used / limit).clamp(0.0, 1.0) : 0.0;
    Color barColor = colors.accent;
    String? warningBadge;
    if (pct >= 1.0) {
      barColor = colors.danger;
      warningBadge = '100% (LIMIT)';
    } else if (pct >= 0.9) {
      barColor = AppColors.terracotta;
      warningBadge = '90%';
    } else if (pct >= 0.75) {
      barColor = colors.warning;
      warningBadge = '75%';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: colors.textSecondary)),
                if (warningBadge != null) ...[
                  const SizedBox(width: 6),
                  EditorialBadge(
                    label: warningBadge,
                    color: barColor,
                    compact: true,
                  ),
                ],
              ],
            ),
            Text('$used / $limit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: colors.textPrimary)),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 5,
            backgroundColor: colors.surfaceElevated,
            valueColor: AlwaysStoppedAnimation<Color>(barColor),
          ),
        ),
      ],
    );
  }
}

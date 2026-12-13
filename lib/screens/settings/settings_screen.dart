import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/family_provider.dart';
import '../../providers/settings_provider.dart';
import '../../config/app_config.dart';
import '../../theme/app_spacing.dart';
import '../../utils/phone_number.dart';
import '../../widgets/common_widgets.dart';
import '../auth/phone_otp_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final settingsProvider = context.watch<SettingsProvider>();
    final authProvider = context.watch<AuthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.settings),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          // Login details: the auth user's phone/email, with "Add" for a
          // missing one (links to this same account, never a new one).
          SectionCard(
            title: l10n.loginDetails,
            children: [
              _loginDetailTile(
                context,
                icon: Icons.phone_android,
                label: l10n.phoneNumber,
                value: (authProvider.user?.phone ?? '').isEmpty
                    ? null
                    : formatPhone(authProvider.user!.phone!),
                addLabel: l10n.addPhone,
                onAdd: () => _addPhone(context),
              ),
              _loginDetailTile(
                context,
                icon: Icons.email_outlined,
                label: l10n.email,
                value: authProvider.user?.email,
                addLabel: l10n.addEmail,
                onAdd: () => _addEmail(context),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Language Section
          SectionCard(
            title: l10n.language,
            children: [
              RadioGroup<String>(
                groupValue: settingsProvider.locale.languageCode,
                onChanged: (value) {
                  if (value != null) {
                    settingsProvider.setLocale(value);
                  }
                },
                child: Column(
                  children: [
                    RadioListTile<String>(
                      title: Text(l10n.english),
                      value: 'en',
                    ),
                    RadioListTile<String>(
                      title: Text(l10n.gujarati),
                      value: 'gu',
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Theme Section
          SectionCard(
            title: l10n.theme,
            children: [
              SwitchListTile(
                // No subtitle: it only echoed the title ("Dark Mode / Dark
                // Mode"); the switch itself shows the state.
                title: Text(l10n.darkMode),
                value: settingsProvider.isDarkMode,
                onChanged: (value) {
                  settingsProvider.setDarkMode(value);
                },
                secondary: Icon(
                  settingsProvider.isDarkMode
                      ? Icons.dark_mode
                      : Icons.light_mode,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // Sync Section
          SectionCard(
            title: l10n.syncData,
            children: [
              ListTile(
                leading: Icon(
                  settingsProvider.isOffline
                      ? Icons.cloud_off
                      : Icons.cloud_done,
                  color: settingsProvider.isOffline
                      ? Colors.orange
                      : Colors.green,
                ),
                title: Text(
                  settingsProvider.isOffline
                      ? l10n.offlineMode
                      : l10n.online,
                ),
                subtitle: settingsProvider.lastSyncTime != null
                    ? Text(l10n.lastSynced(
                        _formatTime(settingsProvider.lastSyncTime!, l10n),
                      ))
                    : null,
              ),
              if (settingsProvider.hasPendingSyncs)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                  child: Row(
                    children: [
                      const Icon(Icons.pending, color: Colors.orange),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          l10n.dataWillSync,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: settingsProvider.isOffline
                          ? null
                          : () => settingsProvider.syncData(),
                      icon: const Icon(Icons.sync),
                      label: Text(l10n.syncData),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: settingsProvider.isOffline
                          ? null
                          : () async {
                              final auth = context.read<AuthProvider>();
                              final family = context.read<FamilyProvider>();
                              try {
                                await settingsProvider.fullSync();
                                await auth.refreshCurrentMember();
                                family.clearSearch();
                                if (auth.currentMember != null) {
                                  await family.loadEgoNetwork(auth.currentMember!.id);
                                }
                                if (context.mounted) {
                                  showAppSnackBar(context, l10n.fullSyncComplete);
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  showAppSnackBar(
                                    context,
                                    friendlyErrorMessage(context, e.toString()),
                                    isError: true,
                                  );
                                }
                              }
                            },
                      icon: const Icon(Icons.cloud_download),
                      label: Text(l10n.fullSync),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),

          // About Section
          SectionCard(
            title: l10n.aboutApp,
            children: [
              ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(l10n.version),
                trailing: Text(AppConfig.appVersion),
              ),
              ListTile(
                leading: const Icon(Icons.privacy_tip_outlined),
                title: Text(l10n.privacyPolicy),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: Text(l10n.privacyNotice),
                      content: Text(l10n.privacyNoticeBody),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(l10n.close),
                        ),
                      ],
                    ),
                  );
                },
              ),
              ListTile(
                leading: const Icon(Icons.description_outlined),
                title: Text(l10n.termsOfService),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  showAppSnackBar(context, l10n.featureComingSoon);
                },
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),

          // Logout Button
          ElevatedButton.icon(
            onPressed: () async {
              final confirmed = await showConfirmDialog(
                context: context,
                title: l10n.logout,
                message: l10n.confirmLogout,
                isDestructive: true,
              );
              if (confirmed) {
                await authProvider.signOut();
              }
            },
            icon: const Icon(Icons.logout),
            label: Text(l10n.logout),
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
        ],
      ),
    );
  }

  Widget _loginDetailTile(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String? value,
    required String addLabel,
    required VoidCallback onAdd,
  }) {
    final missing = value == null || value.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: Icon(icon),
          title: Text(label),
          subtitle: Text(missing ? context.l10n.notAdded : value),
        ),
        if (missing)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: OutlinedButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text(addLabel),
            ),
          ),
      ],
    );
  }

  /// Asks for a value in a dialog; returns it once [parse] accepts it.
  Future<String?> _askValue(
    BuildContext context, {
    required String title,
    required Widget Function() field,
    required String? Function() parse,
  }) {
    final formKey = GlobalKey<FormState>();
    final l10n = context.l10n;
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(
          child: Form(key: formKey, child: field()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, parse());
              }
            },
            child: Text(l10n.sendCode),
          ),
        ],
      ),
    );
  }

  /// Sends the code via [request], then verifies it on [OtpCodeScreen].
  Future<void> _sendAndVerify(
    BuildContext context, {
    required String destination,
    required String changeLabel,
    required String successMessage,
    required Future<bool> Function() request,
    required Future<bool> Function(String code) verify,
  }) async {
    final auth = context.read<AuthProvider>();
    if (!await request()) {
      if (context.mounted) {
        showAppSnackBar(
          context,
          friendlyErrorMessage(context, auth.error ?? ''),
          isError: true,
        );
      }
      return;
    }
    if (!context.mounted) return;
    final done = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => OtpCodeScreen(
          destination: destination,
          changeLabel: changeLabel,
          onVerify: verify,
          onResend: request,
        ),
      ),
    );
    if (done == true && context.mounted) {
      showAppSnackBar(context, successMessage);
    }
  }

  Future<void> _addPhone(BuildContext context) async {
    final l10n = context.l10n;
    final auth = context.read<AuthProvider>();
    final cc = TextEditingController(text: defaultCountryCode);
    final number = TextEditingController();
    final phone = await _askValue(
      context,
      title: l10n.addPhone,
      field: () => PhoneNumberInput(
        countryCodeController: cc,
        numberController: number,
      ),
      parse: () => PhoneNumberInput.e164(cc, number),
    );
    if (phone == null || !context.mounted) return;
    await _sendAndVerify(
      context,
      destination: phone,
      changeLabel: l10n.changeNumber,
      successMessage: l10n.phoneAdded,
      request: () => auth.requestAddPhone(phone),
      verify: (code) => auth.verifyAddedPhone(phone, code),
    );
  }

  Future<void> _addEmail(BuildContext context) async {
    final l10n = context.l10n;
    final auth = context.read<AuthProvider>();
    final controller = TextEditingController();
    final email = await _askValue(
      context,
      title: l10n.addEmail,
      field: () => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.addEmailHint),
          const SizedBox(height: AppSpacing.md),
          TextFormField(
            controller: controller,
            decoration: InputDecoration(
              labelText: l10n.email,
              prefixIcon: const Icon(Icons.email_outlined),
            ),
            keyboardType: TextInputType.emailAddress,
            validator: (v) =>
                (v == null || !v.contains('@')) ? l10n.invalidEmail : null,
          ),
        ],
      ),
      parse: () => controller.text.trim(),
    );
    if (email == null || !context.mounted) return;
    await _sendAndVerify(
      context,
      destination: email,
      changeLabel: l10n.changeEmail,
      successMessage: l10n.emailAdded,
      request: () => auth.requestAddEmail(email),
      verify: (code) => auth.verifyAddedEmail(email, code),
    );
  }

  String _formatTime(DateTime time, dynamic l10n) {
    final now = DateTime.now();
    final diff = now.difference(time);

    if (diff.inMinutes < 1) {
      return l10n.justNow;
    } else if (diff.inHours < 1) {
      return l10n.minutesAgo(diff.inMinutes);
    } else if (diff.inDays < 1) {
      return l10n.hoursAgo(diff.inHours);
    } else {
      return l10n.daysAgo(diff.inDays);
    }
  }
}

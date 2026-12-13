import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_spacing.dart';
import '../../widgets/common_widgets.dart';
import 'phone_otp_screen.dart';

/// Shown by AppNavigator right after a brand-new phone sign-in (no profile, no
/// email — see AuthProvider.needsAccountChoice). "I'm new here" continues to
/// profile creation; "I already have an account" proves an existing email
/// account by code and moves this phone onto it (Edge Function
/// link-phone-to-account), so nobody ends up with two profiles.
class LinkExistingAccountScreen extends StatefulWidget {
  const LinkExistingAccountScreen({super.key});

  @override
  State<LinkExistingAccountScreen> createState() =>
      _LinkExistingAccountScreenState();
}

class _LinkExistingAccountScreenState extends State<LinkExistingAccountScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  bool _askEmail = false;
  bool _isLoading = false;

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _sendEmailCode() async {
    if (_isLoading || !_formKey.currentState!.validate()) return;
    final email = _emailController.text.trim();
    final auth = context.read<AuthProvider>();

    setState(() => _isLoading = true);
    final ok = await auth.sendExistingAccountEmailCode(email);
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (!ok) {
      showAppSnackBar(
        context,
        friendlyErrorMessage(context, auth.error ?? ''),
        isError: true,
      );
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OtpCodeScreen(
          destination: email,
          changeLabel: context.l10n.changeEmail,
          onVerify: (code) => _link(auth, email, code),
          onResend: () => auth.sendExistingAccountEmailCode(email),
        ),
      ),
    );
  }

  /// On an internal link failure the server may already have deleted this
  /// phone account, so don't keep its session: show why, then sign out to
  /// Login (the snackbar lives on the app-wide messenger and survives this).
  Future<bool> _link(AuthProvider auth, String email, String code) async {
    final ok = await auth.linkPhoneToAccount(email, code);
    if (!ok && auth.error == 'vanshavali_link_internal' && mounted) {
      showAppSnackBar(context, friendlyErrorMessage(context, auth.error!),
          isError: true);
      Navigator.of(context).popUntil((r) => r.isFirst);
      await auth.signOut();
    }
    return ok;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final auth = context.read<AuthProvider>();
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: AppSpacing.xxl),
                Icon(Icons.people_alt_outlined,
                    size: 72, color: theme.colorScheme.primary),
                const SizedBox(height: AppSpacing.lg),
                Text(
                  l10n.accountChoiceTitle,
                  style: theme.textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _askEmail ? l10n.existingAccountEmailHint : l10n.accountChoiceBody,
                  style: theme.textTheme.bodyLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpacing.xl),
                if (!_askEmail) ...[
                  ElevatedButton.icon(
                    onPressed: auth.chooseNewAccount,
                    icon: const Icon(Icons.person_add_alt_1),
                    label: Text(l10n.imNewHere),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  OutlinedButton.icon(
                    onPressed: () => setState(() => _askEmail = true),
                    icon: const Icon(Icons.email_outlined),
                    label: Text(l10n.iHaveAccount),
                  ),
                ] else ...[
                  TextFormField(
                    controller: _emailController,
                    decoration: InputDecoration(
                      labelText: l10n.email,
                      prefixIcon: const Icon(Icons.email_outlined),
                    ),
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.email],
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _sendEmailCode(),
                    validator: (v) => (v == null || !v.contains('@'))
                        ? l10n.invalidEmail
                        : null,
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : _sendEmailCode,
                    icon: const Icon(Icons.send),
                    label: _isLoading
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(l10n.sendCode),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  // Also the way out after "No account with this email".
                  OutlinedButton.icon(
                    onPressed: auth.chooseNewAccount,
                    icon: const Icon(Icons.person_add_alt_1),
                    label: Text(l10n.continueAsNew),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                TextButton(
                  onPressed: auth.signOut,
                  child: Text(l10n.logout),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:smart_auth/smart_auth.dart';
import '../../providers/auth_provider.dart';
import '../../theme/app_spacing.dart';
import '../../utils/phone_number.dart';
import '../../widgets/common_widgets.dart';

/// Country-code box ('+91' by default, editable) + mobile-number field.
/// Must sit inside a [Form]: the number field validates via [normalizePhone].
class PhoneNumberInput extends StatelessWidget {
  const PhoneNumberInput({
    super.key,
    required this.countryCodeController,
    required this.numberController,
    this.onSubmitted,
    this.errorText,
  });

  final TextEditingController countryCodeController;
  final TextEditingController numberController;
  final VoidCallback? onSubmitted;

  /// Persistent error under the number field (e.g. the SMS couldn't be sent).
  final String? errorText;

  /// E.164 from the two controllers, or null if invalid.
  static String? e164(TextEditingController cc, TextEditingController n) =>
      normalizePhone(cc.text, n.text);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: TextFormField(
            controller: countryCodeController,
            decoration: InputDecoration(
              labelText: l10n.countryCode,
              prefixText: '+',
              floatingLabelBehavior: FloatingLabelBehavior.always,
            ),
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(4),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: TextFormField(
            controller: numberController,
            decoration: InputDecoration(
              labelText: l10n.phoneNumber,
              prefixIcon: const Icon(Icons.phone_android),
              errorText: errorText,
              errorMaxLines: 3,
            ),
            keyboardType: TextInputType.phone,
            autofillHints: const [AutofillHints.telephoneNumberNational],
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => onSubmitted?.call(),
            validator: (_) =>
                e164(countryCodeController, numberController) == null
                    ? l10n.invalidPhone
                    : null,
          ),
        ),
      ],
    );
  }
}

/// 6-digit code entry shared by phone sign-in, "I already have an account",
/// and Settings → add phone/email. Shows where the code went, a "change"
/// link (pops back), and Resend with a 60 s countdown. Pops `true` once
/// [onVerify] succeeds; on failure shows the provider's error inline and stays.
class OtpCodeScreen extends StatefulWidget {
  const OtpCodeScreen({
    super.key,
    required this.destination,
    required this.changeLabel,
    required this.onVerify,
    required this.onResend,
  });

  final String destination;
  final String changeLabel;
  final Future<bool> Function(String code) onVerify;
  final Future<bool> Function() onResend;

  @override
  State<OtpCodeScreen> createState() => _OtpCodeScreenState();
}

class _OtpCodeScreenState extends State<OtpCodeScreen> {
  static const _resendSeconds = 60;
  final _codeController = TextEditingController();
  Timer? _timer;
  int _secondsLeft = _resendSeconds;
  bool _isLoading = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _startCountdown();
    _listenForSms();
  }

  bool get _isSms => !widget.destination.contains('@');

  // Android SMS User Consent: when the code SMS arrives, Android asks
  // "Allow Vanshavali to read this message?" and we fill + verify the code.
  // No app hash in the SMS needed (apitxt's text is fixed). One message per
  // listen, ~5 min window, so re-listen after Resend.
  Future<void> _listenForSms() async {
    if (!_isSms || !Platform.isAndroid) return;
    final res = await SmartAuth.instance
        .getSmsWithUserConsentApi(matcher: r'\b\d{6}\b');
    final code = res.data?.code;
    if (!mounted || code == null || _isLoading) return;
    _codeController.text = code;
    _verify();
  }

  void _startCountdown() {
    _timer?.cancel();
    _secondsLeft = _resendSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_secondsLeft <= 1) t.cancel();
      setState(() => _secondsLeft--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    if (_isSms && Platform.isAndroid) {
      SmartAuth.instance.removeUserConsentApiListener();
    }
    _codeController.dispose();
    super.dispose();
  }

  String? _providerError() {
    final error = context.read<AuthProvider>().error;
    return error == null ? null : friendlyErrorMessage(context, error);
  }

  Future<void> _verify() async {
    if (_isLoading) return;
    final code = _codeController.text.trim();
    if (code.length != 6) {
      setState(() => _errorText = context.l10n.enterSixDigits);
      return;
    }
    setState(() {
      _isLoading = true;
      _errorText = null;
    });
    final ok = await widget.onVerify(code);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _isLoading = false;
      _errorText = _providerError();
    });
  }

  Future<void> _resend() async {
    setState(() => _errorText = null);
    final ok = await widget.onResend();
    if (!mounted) return;
    if (ok) {
      setState(_startCountdown);
      SmartAuth.instance.removeUserConsentApiListener().then((_) => _listenForSms());
      showAppSnackBar(context, context.l10n.codeResent);
    } else {
      setState(() => _errorText = _providerError());
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.enterCodeTitle)),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.codeSentTo(widget.destination.contains('@')
                    ? widget.destination
                    : formatPhone(widget.destination)),
                style: theme.textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
              TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: Text(widget.changeLabel),
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _codeController,
                autofocus: true,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 6,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineMedium
                    ?.copyWith(letterSpacing: 12),
                decoration: InputDecoration(
                  helperText: widget.destination.contains('@')
                      ? l10n.otpHelperEmail
                      : l10n.otpHelperSms,
                  helperMaxLines: 2,
                  errorText: _errorText,
                  errorMaxLines: 3,
                  counterText: '',
                ),
                onChanged: (v) {
                  if (v.length == 6) _verify();
                },
                onSubmitted: (_) => _verify(),
              ),
              const SizedBox(height: AppSpacing.lg),
              ElevatedButton(
                onPressed: _isLoading ? null : _verify,
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(l10n.verifyCode),
              ),
              const SizedBox(height: AppSpacing.md),
              TextButton(
                onPressed: _secondsLeft > 0 ? null : _resend,
                child: Text(l10n.resendCode),
              ),
              if (_secondsLeft > 0)
                Text(
                  l10n.resendCodeIn(_secondsLeft),
                  style: theme.textTheme.bodyMedium,
                  textAlign: TextAlign.center,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

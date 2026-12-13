import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../models/family_member.dart';
import '../l10n/app_localizations.dart';
import '../services/translation_service.dart';
import '../theme/app_spacing.dart';

/// Extension to easily access localizations
extension LocalizationsExt on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this)!;
}

/// Maps a caught exception to a plain-language, localized message safe to
/// show to non-technical users.
///
/// For this audience, a raw Dart/Postgrest exception string (stack traces,
/// error codes, "PostgrestException: ...") is meaningless and alarming.
/// Never pass `error.toString()` straight into a snackbar or dialog — use
/// this instead. [error] can be the original caught exception, or a string
/// already produced by `.toString()` (e.g. a provider's `error` field) —
/// both are matched the same way.
String friendlyErrorMessage(BuildContext context, Object error) {
  final l10n = context.l10n;
  final text = error.toString().toLowerCase();

  final isOffline =
      text.contains('socketexception') ||
      text.contains('failed host lookup') ||
      text.contains('network is unreachable') ||
      text.contains('no address associated') ||
      text.contains('connection refused') ||
      text.contains('no internet');
  if (isOffline) return l10n.errorNoInternet;

  // Phone OTP / login details (AuthProvider._authCall sentinels + GoTrue
  // codes). Before the generic 429/"error sending"/service buckets below.
  if (text.contains('over_sms_send_rate_limit') ||
      (text.contains('vanshavali_sms_send_failed') &&
          text.contains('statuscode: 429'))) {
    return l10n.errorTooManySms;
  }
  // Checked before the SMS-send bucket: Settings -> Add phone wraps every
  // failure (incl. a 422 phone_exists) in the send sentinel.
  if (text.contains('phone_exists') ||
      text.contains('email_exists') ||
      text.contains('already been registered')) {
    return l10n.errorAlreadyUsedByOther;
  }
  if (text.contains('vanshavali_sms_send_failed')) {
    return l10n.errorSmsSendFailed;
  }
  if (text.contains('otp_expired') ||
      text.contains('token has expired or is invalid') ||
      text.contains('vanshavali_link_invalid_code')) {
    return l10n.errorCodeInvalid;
  }
  // "I already have an account" email send: signInWithOtp(shouldCreateUser:
  // false) on an unknown email → otp_disabled / "signups not allowed". Scoped
  // to that call's sentinel so other screens don't get this message; its
  // other errors (rate limit, ...) fall through to the generic buckets.
  final isLinkEmailSend = text.contains('vanshavali_link_email_send');
  if (text.contains('vanshavali_link_no_account') ||
      (isLinkEmailSend &&
          (text.contains('otp_disabled') ||
              text.contains('signups not allowed')))) {
    return l10n.errorNoAccountWithEmail;
  }
  if (text.contains('vanshavali_link_phone_user_not_empty')) {
    return l10n.errorLinkPhoneNotEmpty;
  }
  if (text.contains('vanshavali_link_email_account_has_other_phone')) {
    return l10n.errorLinkOtherPhone;
  }
  if (text.contains('vanshavali_link_too_many_attempts')) {
    return l10n.errorLinkTooManyAttempts;
  }
  if (text.contains('vanshavali_link_') && !isLinkEmailSend) {
    return l10n.errorServiceFailure;
  }

  // Checked before the generic isServiceFailure bucket below, which would
  // otherwise swallow this into an unhelpful "something went wrong" toast —
  // see SupabaseService.signUpWithEmail for where this is thrown.
  if (text.contains('vanshavali_email_already_registered')) {
    return l10n.errorEmailAlreadyRegistered;
  }

  // GoTrue's own response when signing UP with an email that already has an
  // account (HTTP 422, code user_already_exists). Without this, the AuthApi
  // exception falls through to the generic isServiceFailure bucket below and a
  // returning user who tapped "Create Account" instead of "Log In" gets an
  // unhelpful "something went wrong" — see the signup incident.
  if (text.contains('user already registered') ||
      text.contains('user_already_exists')) {
    return l10n.errorEmailAlreadyRegistered;
  }

  if (text.contains('vanshavali_email_confirmation_required')) {
    return l10n.errorEmailConfirmationRequired;
  }

  // Supabase's own message when confirmations are required and the user
  // tries to sign in before clicking the link — thrown from signInWithPassword.
  if (text.contains('email not confirmed') ||
      text.contains('email_not_confirmed')) {
    return l10n.errorEmailNotConfirmed;
  }

  // Supabase's own guard in updateUser() when the "new" password matches the
  // account's current one — surfaced most often on SetPasswordScreen when a
  // user re-enters a password they'd already set moments earlier.
  if (text.contains('different from the old password') ||
      text.contains('should be different')) {
    return l10n.errorPasswordSameAsOld;
  }

  final isTimeout =
      text.contains('timeoutexception') ||
      text.contains('timed out') ||
      text.contains('timeout');
  if (isTimeout) return l10n.errorTimeout;

  // A relation-link / edit write that RLS filtered out (no permission to edit
  // this node) — thrown as a sentinel by SupabaseService.deleteFamilyMember,
  // or set_member_parents' claimed-profile guard (parent links go through that
  // RPC) — so it doesn't get swallowed by the generic bucket below.
  if (text.contains('vanshavali_edit_not_permitted') ||
      text.contains('cannot modify a claimed profile')) {
    return l10n.errorEditNotPermitted;
  }

  // set_member_parents (migration 018) refuses to replace an existing,
  // different father/mother instead of silently re-parenting someone.
  if (text.contains('vanshavali_parent_already_set')) {
    return l10n.errorParentAlreadySet;
  }

  // A retryable fetch failure means the auth request never actually reached
  // Supabase — effectively a reachability problem (flaky mobile network, DNS,
  // or the auth server briefly unreachable). This is the most likely cause of a
  // signup/login that "just fails" on a weak rural connection, so tell the user
  // to check their connection instead of a vague "our end" message. The exact
  // exception is still recorded to error_logs (ErrorReportingService) so it can
  // be diagnosed later without reproducing the flow.
  // Supabase reached, but its mailer failed (seen on prod with a broken SMTP
  // setup: 500 "Error sending recovery email"). Not an internet problem.
  if (text.contains('error sending')) return l10n.errorEmailSendFailed;
  // A retryable error WITH a 5xx status came back from the server, so the
  // network is fine — only a status-less one is a real reachability failure.
  if (text.contains('authretryablefetchexception') &&
      RegExp(r'statuscode: 5\d\d').hasMatch(text)) {
    return l10n.errorServiceFailure;
  }
  if (text.contains('authretryablefetchexception')) {
    return l10n.errorNoInternet;
  }

  // Supabase's mailer is rate-limited project-wide (seen on prod: a password
  // reset bounced with 429). Tell the user to wait, not "our end failed".
  if (text.contains('over_email_send_rate_limit') ||
      text.contains('email rate limit') ||
      text.contains('statuscode: 429')) {
    return l10n.errorTooManyEmails;
  }
  if (text.contains('invalid_credentials') ||
      text.contains('invalid login credentials')) {
    return l10n.errorWrongPassword;
  }

  final isServiceFailure =
      text.contains('postgrestexception') ||
      text.contains('authexception') ||
      text.contains('authapiexception') ||
      text.contains('storageexception');
  if (isServiceFailure) return l10n.errorServiceFailure;
  return l10n.errorGeneric;
}

/// Common UI widgets
class AppWidgets {
  /// Loading indicator
  static Widget loading({String? message}) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          if (message != null) ...[const SizedBox(height: 16), Text(message)],
        ],
      ),
    );
  }

  /// Error widget
  static Widget error({
    required String message,
    VoidCallback? onRetry,
    required BuildContext context,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 64,
              color: Theme.of(context).colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 24),
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: Text(context.l10n.retry),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// Empty state widget
  static Widget empty({
    required String message,
    String? subtitle,
    IconData icon = Icons.inbox_outlined,
    Widget? action,
  }) {
    return Builder(
      builder: (context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 80,
                color: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 16),
              Text(
                message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 8),
                Text(
                  subtitle,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).textTheme.bodySmall?.color,
                  ),
                ),
              ],
              if (action != null) ...[const SizedBox(height: 24), action],
            ],
          ),
        ),
      ),
    );
  }

  /// Offline banner
  static Widget offlineBanner(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      color: Colors.orange.shade800,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.cloud_off, color: Colors.white, size: 18),
          const SizedBox(width: 8),
          Text(
            context.l10n.offlineMode,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

/// A person's round avatar: their photo when they have one, otherwise their
/// initial. The ONE avatar style for the whole app — Home, Directory,
/// profile header and relation rows each used a different colour (solid
/// green, light green, amber, theme default) and only some showed photos.
class MemberAvatar extends StatelessWidget {
  final FamilyMember? member;
  final double radius;

  const MemberAvatar({super.key, required this.member, this.radius = 24});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final url = member?.avatarUrl;
    return CircleAvatar(
      radius: radius,
      backgroundColor: scheme.primaryContainer,
      // foregroundImage paints over the initial, so the initial shows while
      // the photo loads and stays if it fails.
      // Decode at ~3x the circle (sharp on high-DPI screens) instead of the
      // full 1080px photo: a Directory of avatars stays light on memory.
      foregroundImage: url != null
          ? ResizeImage(CachedNetworkImageProvider(url),
              width: (radius * 6).round(), policy: ResizeImagePolicy.fit)
          : null,
      onForegroundImageError: url != null ? (_, _) {} : null,
      child: Text(
        member?.initial ?? '?',
        style: TextStyle(
          color: scheme.onPrimaryContainer,
          fontSize: radius * 0.8,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// Opens a photo full-screen on black with pinch-to-zoom (owner request):
/// a saved photo (CachedNetworkImageProvider) or one just picked and not yet
/// saved (MemoryImage). Photos are stored at up to 1080px.
void showFullPhoto(BuildContext context, ImageProvider image, String title) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title),
      ),
      body: InteractiveViewer(
        maxScale: 4,
        child: Center(
          child: Image(
            image: image,
            fit: BoxFit.contain,
            width: double.infinity,
            loadingBuilder: (_, child, progress) => progress == null
                ? child
                : const CircularProgressIndicator(color: Colors.white),
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined,
                color: Colors.white54, size: 64),
          ),
        ),
      ),
    ),
  ));
}

/// A card with a title and a padded, top-aligned column of content —
/// the common "Card > Padding > Column(title, ...content)" section pattern
/// repeated across settings, profile, and add-family-member screens.
class SectionCard extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final double titleSpacing;
  final Color? color;

  const SectionCard({
    super.key,
    required this.title,
    required this.children,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.titleSpacing = AppSpacing.md,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    // Always full width: inside a start-aligned Column a Card shrink-wraps,
    // so a short section ("Additional Details") rendered as a narrow stub.
    return SizedBox(
      width: double.infinity,
      child: Card(
        color: color,
        child: Padding(
          padding: padding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              SizedBox(height: titleSpacing),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// Custom text field with translation support
class BilingualTextField extends StatefulWidget {
  final TextEditingController englishController;
  final TextEditingController? gujaratiController;
  final String label;
  final String? gujaratiLabel;
  final String? hint;
  final bool showTranslateButton;
  final bool required;
  final int maxLines;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;

  const BilingualTextField({
    super.key,
    required this.englishController,
    this.gujaratiController,
    required this.label,
    this.gujaratiLabel,
    this.hint,
    this.showTranslateButton = true,
    this.required = false,
    this.maxLines = 1,
    this.keyboardType = TextInputType.text,
    this.validator,
  });

  @override
  State<BilingualTextField> createState() => _BilingualTextFieldState();
}

class _BilingualTextFieldState extends State<BilingualTextField> {
  bool _isTranslating = false;

  Future<void> _translate() async {
    if (widget.gujaratiController == null) return;
    if (widget.englishController.text.isEmpty) return;

    setState(() => _isTranslating = true);

    try {
      final translated = await TranslationService.translateToGujarati(
        widget.englishController.text,
      );

      if (mounted && translated != null && translated.isNotEmpty) {
        widget.gujaratiController!.text = translated;
      }
    } catch (e) {
      debugPrint('Translation error: $e');
    } finally {
      if (mounted) {
        setState(() => _isTranslating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: widget.englishController,
          decoration: InputDecoration(
            labelText: widget.required ? '${widget.label} *' : widget.label,
            hintText: widget.hint,
          ),
          maxLines: widget.maxLines,
          keyboardType: widget.keyboardType,
          validator:
              widget.validator ??
              (widget.required
                  ? (value) =>
                        value?.isEmpty == true ? context.l10n.required : null
                  : null),
        ),
        if (widget.gujaratiController != null) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: widget.gujaratiController,
                  decoration: InputDecoration(
                    labelText:
                        widget.gujaratiLabel ?? '${widget.label} (ગુજરાતી)',
                  ),
                  maxLines: widget.maxLines,
                  keyboardType: widget.keyboardType,
                ),
              ),
              if (widget.showTranslateButton) ...[
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _isTranslating ? null : _translate,
                  icon: _isTranslating
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.translate),
                  tooltip: context.l10n.translateToGujarati,
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}

/// Confirmation dialog
Future<bool> showConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  String? confirmText,
  String? cancelText,
  bool isDestructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(cancelText ?? context.l10n.cancel),
        ),
        ElevatedButton(
          onPressed: () => Navigator.pop(context, true),
          style: isDestructive
              ? ElevatedButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                )
              : null,
          child: Text(confirmText ?? context.l10n.continueText),
        ),
      ],
    ),
  );
  return result ?? false;
}

/// Show snackbar helper
void showAppSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
  Duration duration = const Duration(seconds: 3),
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      duration: duration,
      backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
    ),
  );
}

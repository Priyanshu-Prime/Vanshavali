// Regression tests for friendlyErrorMessage — a returning user who tapped
// "Create Account" hit GoTrue's "User already registered" (422), which fell
// through to the generic "something went wrong on our end" instead of the
// helpful "already exists, please log in" message.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vanshavali/l10n/app_localizations.dart';
import 'package:vanshavali/widgets/common_widgets.dart';

Future<String> _map(WidgetTester tester, Object error) async {
  late String result;
  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [Locale('en')],
    home: Builder(builder: (context) {
      result = friendlyErrorMessage(context, error);
      return const SizedBox();
    }),
  ));
  return result;
}

void main() {
  testWidgets('SMTP failure (500 retryable) is not reported as no-internet',
      (tester) async {
    final msg = await _map(
      tester,
      'AuthRetryableFetchException(message: {"code":"unexpected_failure",'
      '"message":"Error sending recovery email"}, statusCode: 500)',
    );
    expect(msg.toLowerCase(), contains("couldn't send the email"));
  });

  // Both seen on prod 2026-10-10 (exact strings from error_logs): they fell
  // through to "something went wrong on our end".
  testWidgets('email send rate limit (429) maps to "wait a few minutes"',
      (tester) async {
    final msg = await _map(
      tester,
      'AuthApiException(message: For security purposes, you can only request '
      'this after 0 seconds., statusCode: 429, code: over_email_send_rate_limit)',
    );
    expect(msg.toLowerCase(), contains('wait a few minutes'));
  });

  testWidgets('invalid login credentials maps to the wrong-password hint',
      (tester) async {
    final msg = await _map(
      tester,
      'AuthApiException(message: Invalid login credentials, statusCode: 400, '
      'code: invalid_credentials)',
    );
    expect(msg, contains('Forgot Password?'));
  });

  testWidgets('GoTrue "User already registered" maps to the log-in hint, '
      'not the generic error', (tester) async {
    final msg = await _map(
      tester,
      'AuthApiException(message: User already registered, statusCode: 422, '
      'code: user_already_exists)',
    );
    expect(msg.toLowerCase(), contains('already exists'));
    expect(msg.toLowerCase(), isNot(contains('went wrong')));
  });

  testWidgets('user_already_exists code alone also maps correctly',
      (tester) async {
    final msg = await _map(tester, 'AuthApiException: user_already_exists');
    expect(msg.toLowerCase(), contains('already exists'));
  });

  testWidgets('an unrecognized service error still falls back to generic',
      (tester) async {
    final msg = await _map(tester, 'PostgrestException(message: weird db thing)');
    expect(msg.toLowerCase(), contains('went wrong'));
  });

  testWidgets('offline errors map to the no-internet message', (tester) async {
    final msg = await _map(tester, 'SocketException: Failed host lookup');
    expect(msg.toLowerCase(), contains('internet'));
  });

  testWidgets('a retryable auth fetch (server unreachable) maps to the '
      'no-internet message, not the generic one', (tester) async {
    final msg = await _map(
      tester,
      'AuthRetryableFetchException(message: Failed to fetch, statusCode: null)',
    );
    expect(msg.toLowerCase(), contains('internet'));
    expect(msg.toLowerCase(), isNot(contains('went wrong')));
  });

  // ---- Phone OTP sentinels (spec phone-otp-apitxt, criteria 4, 8, 8a).
  group('phone OTP / login details', () {
    testWidgets('SMS send failure -> "couldn\'t send the code" (criterion 4)',
        (tester) async {
      final msg = await _map(
        tester,
        'vanshavali_sms_send_failed AuthApiException(message: Error sending '
        'sms OTP, statusCode: 500, code: unexpected_failure)',
      );
      expect(msg.toLowerCase(), contains("couldn't send the code"));
      expect(msg.toLowerCase(), contains('use email'));
    });

    testWidgets('SMS rate limit (429) -> wait a minute', (tester) async {
      final msg = await _map(
        tester,
        'vanshavali_sms_send_failed AuthApiException(message: For security '
        'purposes, you can only request this after 59 seconds., '
        'statusCode: 429, code: over_sms_send_rate_limit)',
      );
      expect(msg.toLowerCase(), contains('wait a minute'));
    });

    testWidgets('offline during SMS send is still "no internet"',
        (tester) async {
      final msg = await _map(tester,
          'vanshavali_sms_send_failed SocketException: Failed host lookup');
      expect(msg.toLowerCase(), contains('internet'));
    });

    testWidgets('wrong/expired code -> code invalid (criterion 4)',
        (tester) async {
      for (final e in [
        'AuthApiException(message: Token has expired or is invalid, '
            'statusCode: 403, code: otp_expired)',
        'vanshavali_link_invalid_code',
      ]) {
        final msg = await _map(tester, e);
        expect(msg.toLowerCase(), contains('wrong or has expired'), reason: e);
      }
    });

    testWidgets('phone/email taken -> already used (criterion 8)',
        (tester) async {
      for (final e in [
        'AuthApiException(message: Phone number already registered by '
            'another user, statusCode: 422, code: phone_exists)',
        'AuthApiException(message: A user with this email address has '
            'already been registered, statusCode: 422, code: email_exists)',
      ]) {
        final msg = await _map(tester, e);
        expect(msg.toLowerCase(), contains('already used by another account'),
            reason: e);
      }
    });

    // Regression (BUG-2): requestAddPhone wraps every failure in the SMS-send
    // sentinel, so phone_exists must be checked before that bucket.
    testWidgets('taken phone on Settings -> Add phone (SMS-send sentinel) '
        '-> already used (criterion 8)', (tester) async {
      final msg = await _map(
        tester,
        'vanshavali_sms_send_failed AuthApiException(message: A user with '
        'this phone number has already been registered, statusCode: 422, '
        'code: phone_exists)',
      );
      expect(msg.toLowerCase(), contains('already used by another account'));
    });

    testWidgets('unknown email on "I already have an account" -> no account '
        '(criterion 8a)', (tester) async {
      final msg = await _map(
        tester,
        'vanshavali_link_email_send AuthApiException(message: Signups not '
        'allowed for otp, statusCode: 422, code: otp_disabled)',
      );
      expect(msg, 'No account with this email.');
      expect(await _map(tester, 'vanshavali_link_no_account'),
          'No account with this email.');
    });

    testWidgets('A4: "signups not allowed" WITHOUT the link tag is not '
        'mapped to "no account with this email"', (tester) async {
      final msg = await _map(
        tester,
        'AuthApiException(message: Signups not allowed for otp, '
        'statusCode: 422, code: otp_disabled)',
      );
      expect(msg, isNot('No account with this email.'));
    });

    testWidgets('link-email send rate limit falls through to the generic '
        'email bucket, not a link error', (tester) async {
      final msg = await _map(
        tester,
        'vanshavali_link_email_send AuthApiException(message: For security '
        'purposes, you can only request this after 3 seconds., '
        'statusCode: 429, code: over_email_send_rate_limit)',
      );
      expect(msg.toLowerCase(), contains('wait a few minutes'));
    });

    testWidgets('link function errors map to their own messages',
        (tester) async {
      expect(await _map(tester, 'vanshavali_link_phone_user_not_empty'),
          contains('already has its own profile'));
      expect(
          await _map(tester, 'vanshavali_link_email_account_has_other_phone'),
          contains('different mobile number'));
      expect(await _map(tester, 'vanshavali_link_too_many_attempts'),
          contains('Too many wrong codes'));
      expect((await _map(tester, 'vanshavali_link_internal')).toLowerCase(),
          contains('went wrong'));
    });
  });
}

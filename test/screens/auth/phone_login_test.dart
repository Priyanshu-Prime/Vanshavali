// Spec phone-otp-apitxt criteria 1-4 at widget level: phone-first login,
// email/phone toggle, inline validation that sends nothing, and the shared
// OtpCodeScreen (resend countdown, wrong-code error). AuthProvider is faked
// via forTesting() like create_profile_avatar_test.dart.

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:vanshavali/l10n/app_localizations.dart';
import 'package:vanshavali/providers/auth_provider.dart';
import 'package:vanshavali/screens/auth/login_screen.dart';
import 'package:vanshavali/screens/auth/phone_otp_screen.dart';

class _FakeAuth extends AuthProvider {
  _FakeAuth({this.sendOk = true}) : super.forTesting();
  final bool sendOk;
  final sent = <String>[];
  String? fakeError;

  @override
  String? get error => fakeError;

  @override
  Future<bool> sendPhoneOtp(String phone) async {
    sent.add(phone);
    if (!sendOk) {
      fakeError = 'vanshavali_sms_send_failed AuthApiException(statusCode: 500)';
    }
    return sendOk;
  }
}

Widget _wrap(AuthProvider auth, Widget child) => ChangeNotifierProvider.value(
      value: auth,
      child: MaterialApp(
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('gu')],
        home: child,
      ),
    );

Finder _field(String label) => find.byWidgetPredicate(
    (w) => w is TextField && w.decoration?.labelText == label);

void main() {
  group('LoginScreen (criteria 1, 2)', () {
    testWidgets('opens in phone mode with +91 and a Send code button',
        (tester) async {
      await tester.pumpWidget(_wrap(_FakeAuth(), const LoginScreen()));
      expect(_field('Mobile number'), findsOneWidget);
      expect(find.text('91'), findsOneWidget); // country code default
      expect(find.text('Send code'), findsOneWidget);
      expect(find.text('Use email instead'), findsOneWidget);
      expect(_field('Email'), findsNothing);
      expect(find.text("Don't have an account?"), findsNothing);
    });

    testWidgets('"Use email instead" <-> "Use mobile number instead"',
        (tester) async {
      await tester.pumpWidget(_wrap(_FakeAuth(), const LoginScreen()));
      await tester.ensureVisible(find.text('Use email instead'));
      await tester.tap(find.text('Use email instead'));
      await tester.pumpAndSettle();
      expect(_field('Email'), findsOneWidget);
      expect(_field('Mobile number'), findsNothing);
      expect(find.text("Don't have an account?"), findsOneWidget);

      final back = find.text('Use mobile number instead');
      await tester.ensureVisible(back);
      await tester.tap(back);
      await tester.pumpAndSettle();
      expect(_field('Mobile number'), findsOneWidget);
      expect(_field('Email'), findsNothing);
    });

    testWidgets('invalid +91 number shows the inline error and sends nothing',
        (tester) async {
      final auth = _FakeAuth();
      await tester.pumpWidget(_wrap(auth, const LoginScreen()));
      await tester.enterText(_field('Mobile number'), '98765'); // too short
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      expect(find.textContaining('10-digit mobile number'), findsOneWidget);
      expect(auth.sent, isEmpty);
    });

    testWidgets('valid number (with leading 0 and dashes) sends E.164 and '
        'opens the code screen showing the number', (tester) async {
      final auth = _FakeAuth();
      await tester.pumpWidget(_wrap(auth, const LoginScreen()));
      await tester.enterText(_field('Mobile number'), '098765-43210');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      expect(auth.sent, ['+919876543210']);
      expect(find.byType(OtpCodeScreen), findsOneWidget);
      expect(find.textContaining('+91 98765 43210'), findsOneWidget);
      expect(find.text('Change number'), findsOneWidget);
    });

    testWidgets('send failure shows the bilingual "couldn\'t send" message '
        'and stays on login (criterion 4)', (tester) async {
      final auth = _FakeAuth(sendOk: false);
      await tester.pumpWidget(_wrap(auth, const LoginScreen()));
      await tester.enterText(_field('Mobile number'), '9876543210');
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      expect(find.textContaining("couldn't send the code"), findsWidgets);
      expect(find.byType(OtpCodeScreen), findsNothing);
    });
  });

  group('OtpCodeScreen (criteria 3, 4)', () {
    Widget otp(_FakeAuth auth, Future<bool> Function(String) onVerify,
            {Future<bool> Function()? onResend}) =>
        _wrap(
          auth,
          OtpCodeScreen(
            destination: '+919000000001',
            changeLabel: 'Change number',
            onVerify: onVerify,
            onResend: onResend ?? () async => true,
          ),
        );

    testWidgets('Resend is disabled with a countdown for 60 s, then enabled',
        (tester) async {
      var resends = 0;
      await tester.pumpWidget(otp(_FakeAuth(), (_) async => true,
          onResend: () async {
        resends++;
        return true;
      }));
      Finder resendButton() =>
          find.widgetWithText(TextButton, 'Resend code');
      expect(find.text('Resend code in 60 s'), findsOneWidget);
      expect(tester.widget<TextButton>(resendButton()).onPressed, isNull);

      await tester.pump(const Duration(seconds: 59));
      expect(find.text('Resend code in 1 s'), findsOneWidget);
      expect(tester.widget<TextButton>(resendButton()).onPressed, isNull);

      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('Resend code in'), findsNothing);
      expect(tester.widget<TextButton>(resendButton()).onPressed, isNotNull);

      await tester.tap(resendButton());
      await tester.pump();
      expect(resends, 1);
      expect(find.text('Resend code in 60 s'), findsOneWidget,
          reason: 'a successful resend restarts the countdown');
      await tester.pump(const Duration(seconds: 61)); // drain timers
    });

    testWidgets('wrong code shows the error inline and stays on the screen',
        (tester) async {
      final auth = _FakeAuth()
        ..fakeError = 'AuthApiException(message: Token has expired or is '
            'invalid, statusCode: 403, code: otp_expired)';
      final tried = <String>[];
      await tester.pumpWidget(otp(auth, (code) async {
        tried.add(code);
        return false;
      }));
      await tester.enterText(find.byType(TextField), '000000'); // auto-submits
      await tester.pump();
      expect(tried, ['000000']);
      expect(find.textContaining('wrong or has expired'), findsOneWidget);
      expect(find.byType(OtpCodeScreen), findsOneWidget);
      await tester.pump(const Duration(seconds: 61));
    });

    testWidgets('fewer than 6 digits asks for 6 and does not verify',
        (tester) async {
      var calls = 0;
      await tester.pumpWidget(otp(_FakeAuth(), (_) async {
        calls++;
        return true;
      }));
      await tester.enterText(find.byType(TextField), '123');
      await tester.tap(find.text('Verify'));
      await tester.pump();
      expect(calls, 0);
      expect(find.text('Enter the 6-digit code'), findsOneWidget);
      await tester.pump(const Duration(seconds: 61));
    });
  });
}

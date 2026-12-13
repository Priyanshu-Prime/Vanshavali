// Flow: phone OTP sign-in (spec phone-otp-apitxt, criteria 1, 3, 4, 5, 8a-new).
// Uses the config.toml test number +91 9000000001 (fixed code 123456, no SMS).
// Any other number reaches the real Send SMS hook, which fails locally (no
// apitxt key) -> criterion 4's send-failure path.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vanshavali/screens/auth/phone_otp_screen.dart';
import 'package:vanshavali/services/supabase_service.dart';

import '../harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('SMS send failure shows "couldn\'t send the code" and stays on '
      'Login (criterion 4)', (tester) async {
    await resetAppState(skipOnboarding: true);
    await bootApp(tester);

    await phoneSendCode(tester, '9123456780'); // not a test number
    await pumpUntilFound(tester, find.textContaining("couldn't send the code"));
    expect(find.textContaining("couldn't send the code"), findsWidgets);
    expect(find.byType(OtpCodeScreen), findsNothing);
    expect(SupabaseService.currentUser, isNull);
  });

  testWidgets('new phone user: wrong code stays, right code -> "No, I\'m new" '
      '-> profile form -> Home, never SetPassword (criteria 1, 3, 4, 5, 8a)',
      (tester) async {
    await resetAppState(skipOnboarding: true);
    await bootApp(tester);

    await phoneSendCode(tester, '9000000001');
    await pumpUntilFound(tester, find.byType(OtpCodeScreen));
    expect(find.textContaining('+91 90000 00001'), findsOneWidget);
    expect(find.text('Change number'), findsOneWidget);
    expect(find.textContaining('Resend code in'), findsOneWidget);

    // Criterion 4: wrong code -> inline error, still on the code screen.
    await enterOtp(tester, '000000');
    await pumpUntilFound(tester, find.textContaining('wrong or has expired'));
    expect(find.textContaining('wrong or has expired'), findsOneWidget);
    expect(find.byType(OtpCodeScreen), findsOneWidget);
    expect(SupabaseService.currentUser, isNull);

    // Criterion 3: right code signs in; brand-new phone account -> 8a choice.
    await enterOtp(tester, '123456');
    await pumpUntilFound(tester, find.text("No, I'm new"));
    expect(SupabaseService.currentUser?.phone, '919000000001');
    expect(find.text('Yes, I signed up with my email'), findsOneWidget);

    await tapButton(tester, "No, I'm new");
    await createProfile(tester, 'Phoneuser', 'Patel');

    // Criterion 5: a phone account is never forced to set a password.
    expect(find.text('Set a Password'), findsNothing);
    expect(find.text('Complete Your Profile'), findsNothing);
    final me = await SupabaseService.getCurrentUserProfile();
    expect(me?.firstNameEn, 'Phoneuser');
    await waitForFamilyIdle(tester);
  });
}

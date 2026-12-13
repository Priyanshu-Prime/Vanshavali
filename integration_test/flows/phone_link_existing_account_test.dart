// Flow: "I already have an account" (spec phone-otp-apitxt criterion 8a). An
// email user with a profile signs in by phone (+91 9000000002, a test number)
// and maps the phone onto the email account instead of duplicating it.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vanshavali/screens/auth/login_screen.dart';
import 'package:vanshavali/services/supabase_service.dart';

import '../harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('phone sign-in -> "Yes, I signed up with my email" -> email code '
      '-> Home with the EXISTING profile; one auth user keeps the phone',
      (tester) async {
    await resetAppState(skipOnboarding: true);
    await bootApp(tester);

    // 1. Existing email account with a profile.
    final email = 'test+${DateTime.now().millisecondsSinceEpoch}@example.com';
    await signUp(tester, email: email);
    final emailUserId = SupabaseService.currentUser!.id;
    await createProfile(tester, 'Emailuser', 'Desai');
    await waitForFamilyIdle(tester);

    await SupabaseService.signOut();
    await pumpUntilFound(tester, find.byType(LoginScreen));
    await tester.pumpAndSettle();

    // 2. Phone sign-in creates a throwaway phone-only user P.
    await phoneSendCode(tester, '9000000002');
    await enterOtp(tester, '123456');
    await pumpUntilFound(tester, find.text('Yes, I signed up with my email'));
    final phoneUserId = SupabaseService.currentUser!.id;
    expect(phoneUserId, isNot(emailUserId));

    // 3. Map it onto the email account.
    await tapButton(tester, 'Yes, I signed up with my email');
    await enterInField(tester, 'email', email);
    await tapButton(tester, 'Send code');
    await enterOtp(tester, await mailpitCode(email));

    await pumpUntilFound(tester, find.textContaining('Emailuser'),
        timeout: const Duration(seconds: 20));
    expect(find.textContaining('Emailuser'), findsWidgets,
        reason: 'lands on Home with the existing profile');
    expect(find.text('Complete Your Profile'), findsNothing);
    expect(SupabaseService.currentUser!.id, emailUserId);
    expect((await SupabaseService.getCurrentUserProfile())?.firstNameEn,
        'Emailuser');

    // 4. DB: exactly one auth user has the phone, it's E; P is gone.
    final admin = adminClient();
    final users = await admin.auth.admin.listUsers(perPage: 1000);
    final withPhone = users.where((u) => u.phone == '919000000002').toList();
    expect(withPhone.map((u) => u.id), [emailUserId]);
    expect(users.where((u) => u.id == phoneUserId), isEmpty,
        reason: 'the throwaway phone-only auth user must be deleted');
    expect(withPhone.single.phoneConfirmedAt, isNotNull);
    await admin.dispose();
    await waitForFamilyIdle(tester);
  });
}


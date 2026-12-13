// Flow: Settings -> "Login details" (spec phone-otp-apitxt criteria 6, 7, 8).
// Add a missing email to a phone account, add a missing phone to an email
// account, and try a phone another account already uses. Test numbers
// +91 9000000001/2 have the fixed code 123456 (no SMS).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vanshavali/services/supabase_service.dart';

import '../harness.dart';

Future<void> _openSettings(WidgetTester tester) async {
  await tapNavTab(tester, 'Settings');
  await tester.pumpAndSettle();
  await pumpUntilFound(tester, find.text('Login details'));
}

Future<void> _addPhone(WidgetTester tester, String national) async {
  await tapButton(tester, 'Add mobile number');
  await tester.pumpAndSettle();
  final field = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byWidgetPredicate((w) =>
          w is TextField && w.decoration?.labelText == 'Mobile number'));
  await tester.enterText(field, national);
  await tapButton(tester, 'Send code');
  await tester.pumpAndSettle(const Duration(seconds: 5));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('phone-only account adds an email via the emailed code '
      '(criterion 7)', (tester) async {
    await resetAppState(skipOnboarding: true);
    await bootApp(tester);

    await phoneSendCode(tester, '9000000001');
    await enterOtp(tester, '123456');
    await tapButton(tester, "No, I'm new");
    await createProfile(tester, 'Addmail', 'Shah');
    await waitForFamilyIdle(tester);

    await _openSettings(tester);
    expect(find.text('+91 90000 00001'), findsOneWidget);
    expect(find.text('Not added'), findsOneWidget);

    final email = 'test+${DateTime.now().millisecondsSinceEpoch}@example.com';
    await tapButton(tester, 'Add email');
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        email);
    await tapButton(tester, 'Send code');
    await enterOtp(tester, await mailpitCode(email));

    await pumpUntilFound(tester, find.text(email));
    expect(find.text(email), findsOneWidget);
    expect(find.text('Not added'), findsNothing);
    expect(SupabaseService.currentUser?.email, email);
    await waitForFamilyIdle(tester);
  });

  testWidgets('email-only account adds a phone; same account, shown formatted '
      '(criterion 6)', (tester) async {
    await resetAppState(skipOnboarding: true);
    await bootApp(tester);

    await signUp(tester);
    final userId = SupabaseService.currentUser!.id;
    await createProfile(tester, 'Addphone', 'Mehta');
    await waitForFamilyIdle(tester);

    await _openSettings(tester);
    expect(find.text('Not added'), findsOneWidget);
    await _addPhone(tester, '9000000002');
    await enterOtp(tester, '123456');

    await pumpUntilFound(tester, find.text('+91 90000 00002'));
    expect(find.text('+91 90000 00002'), findsOneWidget);
    expect(find.text('Not added'), findsNothing);
    expect(SupabaseService.currentUser!.id, userId,
        reason: 'the phone links to the same account, no new one');
    await waitForFamilyIdle(tester);
  });

  testWidgets('adding a phone another account already uses shows "already '
      'used" and changes nothing (criterion 8)', (tester) async {
    await resetAppState(skipOnboarding: true);
    await bootApp(tester);

    // The previous test gave 9000000002 to another account.
    await signUp(tester);
    await createProfile(tester, 'Taken', 'Joshi');
    await waitForFamilyIdle(tester);

    await _openSettings(tester);
    await _addPhone(tester, '9000000002');
    await pumpUntilFound(
        tester, find.textContaining('already used by another account'));
    expect(find.textContaining('already used by another account'),
        findsWidgets);
    expect(find.text('Not added'), findsOneWidget);
    await SupabaseService.client.auth.refreshSession();
    expect(SupabaseService.currentUser?.phone ?? '', isEmpty);
    await waitForFamilyIdle(tester);
  });
}

// Flow: create your own profile (scenarios 3.1 / Phase 2-3). Sign up WITHOUT
// an invite code, fill the required name fields on "Complete Your Profile",
// save, and land on Home showing that name — verifying the created row is
// linked to the auth user (createProfile stamps auth_user_id) and persisted.

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:vanshavali/services/supabase_service.dart';

import '../harness.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('signing up without a code lets you create your own profile',
      (tester) async {
    await resetAppState(skipOnboarding: true);
    await bootApp(tester);

    await signUp(tester); // no invite code -> manual profile creation
    expect(SupabaseService.currentUser, isNotNull,
        reason: 'signup must establish a session');

    // Fill the required fields (names, gender, village) and save.
    await createProfile(tester, 'Kiran', 'Solanki');

    // Land on Home showing the newly created person.
    await pumpUntilFound(tester, find.textContaining('Kiran'));
    expect(find.textContaining('Kiran'), findsWidgets,
        reason: 'after creating a profile, Home should show that person');
    expect(find.text('Complete Your Profile'), findsNothing,
        reason: 'the creation form should be gone once the profile is saved');

    // The created row is linked to the auth user server-side.
    final me = await SupabaseService.getCurrentUserProfile();
    expect(me, isNotNull,
        reason: 'the created profile must be linked to the auth user');
    expect(me!.firstNameEn, 'Kiran');
  });
}

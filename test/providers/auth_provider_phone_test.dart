// Spec phone-otp-apitxt criteria 5 and 8a: the AppNavigator gates
// needsPasswordPrompt (SetPasswordScreen) and needsAccountChoice
// (LinkExistingAccountScreen) are pure reads of the auth user + profile, so
// they're tested through the forTesting(user:) seam.

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:vanshavali/models/family_member.dart';
import 'package:vanshavali/providers/auth_provider.dart';

User _user({String? email, String? phone, String? phoneConfirmedAt}) => User(
      id: 'u1',
      appMetadata: const {},
      userMetadata: const {},
      aud: 'authenticated',
      createdAt: '2026-01-01T00:00:00Z',
      email: email,
      phone: phone,
      phoneConfirmedAt: phoneConfirmedAt,
    );

FamilyMember _member({bool hasPassword = false}) => FamilyMember(
      id: 'm1',
      createdAt: DateTime(2020, 1, 1),
      firstNameEn: 'Test',
      lastNameEn: 'Person',
      deepDetails: hasPassword ? const {'has_password': true} : const {},
    );

const _confirmed = '2026-01-01T00:00:00Z';

void main() {
  group('needsPasswordPrompt (criterion 5)', () {
    test('phone account with no password is NOT forced onto SetPassword', () {
      final p = AuthProvider.forTesting(
        status: AuthStatus.authenticated,
        currentMember: _member(),
        user: _user(phone: '919000000001', phoneConfirmedAt: _confirmed),
      );
      expect(p.hasConfirmedPhone, isTrue);
      expect(p.needsPasswordPrompt, isFalse);
    });

    test('magic-link-only email account with no password keeps the prompt',
        () {
      final p = AuthProvider.forTesting(
        status: AuthStatus.authenticated,
        currentMember: _member(),
        user: _user(email: 'a@example.com'),
      );
      expect(p.needsPasswordPrompt, isTrue);
    });

    test('unconfirmed phone does not exempt the account', () {
      final p = AuthProvider.forTesting(
        status: AuthStatus.authenticated,
        currentMember: _member(),
        user: _user(email: 'a@example.com', phone: '919000000001'),
      );
      expect(p.needsPasswordPrompt, isTrue);
    });

    test('email account with a password: no prompt', () {
      final p = AuthProvider.forTesting(
        status: AuthStatus.authenticated,
        currentMember: _member(hasPassword: true),
        user: _user(email: 'a@example.com'),
      );
      expect(p.needsPasswordPrompt, isFalse);
    });
  });

  group('needsAccountChoice (criterion 8a)', () {
    test('fresh phone-only account with no profile must choose', () {
      final p = AuthProvider.forTesting(
        status: AuthStatus.authenticated,
        user: _user(phone: '919000000001', phoneConfirmedAt: _confirmed),
      );
      expect(p.needsAccountChoice, isTrue);
    });

    test('phone account that already has a profile goes straight on', () {
      final p = AuthProvider.forTesting(
        status: AuthStatus.authenticated,
        currentMember: _member(),
        user: _user(phone: '919000000001', phoneConfirmedAt: _confirmed),
      );
      expect(p.needsAccountChoice, isFalse);
    });

    test('account with an email (email signup, no profile yet) never sees it',
        () {
      final p = AuthProvider.forTesting(
        status: AuthStatus.authenticated,
        user: _user(
            email: 'a@example.com',
            phone: '919000000001',
            phoneConfirmedAt: _confirmed),
      );
      expect(p.needsAccountChoice, isFalse);
    });

    test('email-only account with no profile never sees it', () {
      final p = AuthProvider.forTesting(
        status: AuthStatus.authenticated,
        user: _user(email: 'a@example.com'),
      );
      expect(p.needsAccountChoice, isFalse);
    });

    test('not while signed out', () {
      final p = AuthProvider.forTesting(
        user: _user(phone: '919000000001', phoneConfirmedAt: _confirmed),
      );
      expect(p.needsAccountChoice, isFalse);
    });

    test('"No, I\'m new" clears the gate (then profile creation)', () async {
      final p = AuthProvider.forTesting(
        status: AuthStatus.authenticated,
        user: _user(phone: '919000000001', phoneConfirmedAt: _confirmed),
      );
      await p.chooseNewAccount();
      expect(p.needsAccountChoice, isFalse);
      expect(p.hasProfile, isFalse);
    });
  });
}

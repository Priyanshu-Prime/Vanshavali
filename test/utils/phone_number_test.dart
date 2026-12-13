// Spec phone-otp-apitxt criterion 2 (validation) — normalizePhone decides
// whether the login/add-phone forms send anything at all, so every rejected
// shape here is a request that must never go out.

import 'package:flutter_test/flutter_test.dart';
import 'package:vanshavali/utils/phone_number.dart';

void main() {
  group('normalizePhone (criterion 2)', () {
    test('+91: exactly 10 digits -> E.164', () {
      expect(normalizePhone('91', '9876543210'), '+919876543210');
    });

    test('+91: strips spaces, dashes and a leading 0', () {
      expect(normalizePhone('91', '098765 43210'), '+919876543210');
      expect(normalizePhone('91', '98765-43210'), '+919876543210');
      expect(normalizePhone('91', ' 0 98765-432 10 '), '+919876543210');
    });

    test('country code tolerates a leading + and whitespace', () {
      expect(normalizePhone('+91', '9876543210'), '+919876543210');
      expect(normalizePhone(' 91 ', '9876543210'), '+919876543210');
    });

    test('+91: 9 or 11 digits are rejected', () {
      expect(normalizePhone('91', '987654321'), isNull);
      expect(normalizePhone('91', '98765432101'), isNull);
    });

    test('other codes: 6 and 14 digits accepted, 5 and 15 rejected', () {
      expect(normalizePhone('1', '123456'), '+1123456');
      expect(normalizePhone('44', '12345678901234'), '+4412345678901234');
      expect(normalizePhone('1', '12345'), isNull);
      expect(normalizePhone('44', '123456789012345'), isNull);
    });

    test('bad country code is rejected', () {
      expect(normalizePhone('', '9876543210'), isNull);
      expect(normalizePhone('12345', '9876543210'), isNull);
      expect(normalizePhone('9a', '9876543210'), isNull);
    });

    test('non-digit characters in the number are rejected', () {
      expect(normalizePhone('91', '98765abc10'), isNull);
      expect(normalizePhone('91', '(98765)43210'), isNull);
      expect(normalizePhone('91', ''), isNull);
    });
  });

  group('formatPhone', () {
    test('Indian number from GoTrue (digits only) is grouped 5+5', () {
      expect(formatPhone('919876543210'), '+91 98765 43210');
    });

    test('leading + is tolerated', () {
      expect(formatPhone('+919876543210'), '+91 98765 43210');
    });

    test('other country codes show as + and the digits', () {
      expect(formatPhone('4412345678'), '+4412345678');
      expect(formatPhone('+1234567'), '+1234567');
    });
  });
}

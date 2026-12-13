// Criterion 9 of every spec (and scenario 5.2): every user-facing key exists
// in both app_en.arb and app_gu.arb.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

Set<String> _keys(String path) =>
    (jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>)
        .keys
        .where((k) => !k.startsWith('@'))
        .toSet();

void main() {
  test('app_en.arb and app_gu.arb have the same message keys', () {
    final en = _keys('lib/l10n/app_en.arb');
    final gu = _keys('lib/l10n/app_gu.arb');
    expect(en.difference(gu), isEmpty, reason: 'missing in app_gu.arb');
    expect(gu.difference(en), isEmpty, reason: 'missing in app_en.arb');
  });
}

/// Default country code shown on the phone fields (India). User-editable.
const String defaultCountryCode = '91';

/// Builds an E.164 number (`+<cc><n>`) from a [countryCode] (1–4 digits, an
/// optional leading '+' is tolerated) and a national [number]. Spaces, dashes
/// and leading zeros are stripped. +91 needs exactly 10 digits; any other code
/// 6–14. Returns null when invalid, so callers send no request.
String? normalizePhone(String countryCode, String number) {
  final cc = countryCode.trim().replaceFirst('+', '');
  if (!RegExp(r'^\d{1,4}$').hasMatch(cc)) return null;
  final n = number.replaceAll(RegExp(r'[\s-]'), '').replaceFirst(RegExp(r'^0+'), '');
  if (!RegExp(r'^\d+$').hasMatch(n)) return null;
  final ok = cc == '91' ? n.length == 10 : n.length >= 6 && n.length <= 14;
  return ok ? '+$cc$n' : null;
}

/// Display form of a stored phone (GoTrue keeps digits only, e.g.
/// "919876543210"; a leading '+' is tolerated): "+91 98765 43210".
/// Other country codes can't be split without a code table, so they show
/// as "+" followed by the digits.
String formatPhone(String phone) {
  final d = phone.replaceAll(RegExp(r'\D'), '');
  if (d.length == 12 && d.startsWith(defaultCountryCode)) {
    return '+${d.substring(0, 2)} ${d.substring(2, 7)} ${d.substring(7)}';
  }
  return '+$d';
}

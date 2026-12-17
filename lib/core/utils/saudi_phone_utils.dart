/// Saudi mobile numbers in E.164: `+966` + 9 digits (mobiles start with `5`).
/// Matches formats used by WhatsApp (`wa.me/9665…`) and typical OTP APIs (`+9665…`).
// shortcut: Egyptian mobiles (+20 1XXXXXXXXX) while testing on the demo; revert this commit to go back to Saudi before production.
abstract final class SaudiPhoneUtils {
  static const String dialCodeDigits = '20';
  static const int nationalLength = 10;

  /// Strips to the 9-digit national mobile part (e.g. `501234567`).
  static String stripToNationalDigits(String raw) {
    var d = raw.replaceAll(RegExp(r'\D'), '');
    if (d.isEmpty) return '';
    if (d.startsWith('00')) {
      d = d.substring(2);
    }
    if (d.startsWith(dialCodeDigits)) {
      d = d.substring(dialCodeDigits.length);
    } else if (d.startsWith('0')) {
      d = d.substring(1);
    }
    if (d.length > nationalLength) {
      d = d.substring(0, nationalLength);
    }
    return d;
  }

  /// Full international form sent to the backend (WhatsApp-friendly E.164).
  static String toE164(String raw) {
    final national = stripToNationalDigits(raw);
    if (national.isEmpty) return '';
    return '+$dialCodeDigits$national';
  }

  /// Saudi mobile: nine digits after country code, starting with `5`.
  static bool isValidSaudiMobile(String e164) {
    return RegExp(r'^\+201[0125]\d{8}$').hasMatch(e164);
  }
}

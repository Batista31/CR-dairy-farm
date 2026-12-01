// Implements: REG-001, REG-006, AUTH-001, VMG-002
// Form validation. TypeScript twin: functions/src/domain/validation.ts (tested against code/contract/vectors/signup.json).

// @req REG-001, REG-006, AUTH-001, VMG-002
class Validators {
  Validators._();

  /// Length in Unicode code points, the same way the server counts it, so Telugu text is measured identically.
  static int length(String text) => text.runes.length;

  static final RegExp _tenDigits = RegExp(r'^\d{10}$');

  /// Exactly 10 digits after +91 (AUTH-001).
  static bool isTenDigitPhone(String digits) => _tenDigits.hasMatch(digits);

  static String? _length(String value, int min, int max) {
    if (min > 0 && value.isEmpty) return 'required';
    final n = length(value);
    if (n < min || n > max) return 'length';
    return null;
  }

  /// Name 2-60, shop 2-80, address 5-200, area optional up to 60 (REG-001). Returns field -> 'required' | 'length'.
  static Map<String, String> profile({required String name, required String shopName, required String address, required String area}) {
    final errors = <String, String>{};
    void check(String field, String? code) {
      if (code != null) errors[field] = code;
    }

    check('name', _length(name.trim(), 2, 60));
    check('shopName', _length(shopName.trim(), 2, 80));
    check('address', _length(address.trim(), 5, 200));
    check('area', _length(area.trim(), 0, 60));
    return errors;
  }

  static Map<String, String> signup({required String name, required String shopName, required String address, required String area, required String? language}) {
    final errors = profile(name: name, shopName: shopName, address: address, area: area);
    if (language != 'en' && language != 'te') errors['language'] = 'invalid';
    return errors;
  }

  /// A reason of at least [min] characters and at most 200 (REG-006). Returns null when fine, else 'required' | 'length'.
  static String? reason(String? text, {int min = 5}) {
    final value = (text ?? '').trim();
    if (value.isEmpty) return 'required';
    final n = length(value);
    return n < min || n > 200 ? 'length' : null;
  }
}

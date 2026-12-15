// Finds phone numbers in the text a host writes on the live screen.
// The server uses the same rules (services/overlay_service.py); keep the two
// in step. Seven or more digits in a row count as a phone number, even with
// spaces or symbols between them, with the letter "o" typed instead of a zero,
// or with the digits spelled out ("zero eight zero ...").
class PhoneFilter {
  static const int _digitsForPhone = 7;

  static const Map<String, String> _numberWords = {
    'zero': '0',
    'one': '1',
    'two': '2',
    'three': '3',
    'four': '4',
    'five': '5',
    'six': '6',
    'seven': '7',
    'eight': '8',
    'nine': '9',
  };

  static final RegExp _letters = RegExp(r'[a-z]+');
  static final RegExp _oNextToDigit = RegExp(r'(?<=[0-9])o|o(?=[0-9])');
  static final RegExp _anyLetter = RegExp(r'\p{L}', unicode: true);

  static bool containsPhoneNumber(String text) {
    var value = text.toLowerCase();
    // Full-width digits (０-９) count as digits.
    value = String.fromCharCodes(value.runes.map(
        (r) => (r >= 0xFF10 && r <= 0xFF19) ? r - 0xFF10 + 0x30 : r));
    value = value.replaceAllMapped(
        _letters, (m) => _numberWords[m[0]] ?? m[0]!);
    value = value.replaceAll(_oNextToDigit, '0');

    var run = 0;
    for (final char in value.split('')) {
      final code = char.codeUnitAt(0);
      if (code >= 0x30 && code <= 0x39) {
        run++;
        if (run >= _digitsForPhone) return true;
      } else if (_anyLetter.hasMatch(char)) {
        run = 0;
      }
    }
    return false;
  }
}

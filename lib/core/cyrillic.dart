/// Uzbek Latin to Uzbek Cyrillic, for the app's own texts: one Uzbek text is kept
/// for both alphabets. Names, placeholders and links stay as they are.
library;

const _letters = {
  'o‘': 'ў', 'g‘': 'ғ', 'sh': 'ш', 'ch': 'ч', 'ts': 'ц', 'yo': 'ё', 'yu': 'ю', 'ya': 'я', 'ye': 'е', //
  'a': 'а', 'b': 'б', 'd': 'д', 'e': 'е', 'f': 'ф', 'g': 'г', 'h': 'ҳ', 'i': 'и', 'j': 'ж', 'k': 'к', 'l': 'л',
  'm': 'м', 'n': 'н', 'o': 'о', 'p': 'п', 'q': 'қ', 'r': 'р', 's': 'с', 't': 'т', 'u': 'у', 'v': 'в', 'x': 'х',
  'y': 'й', 'z': 'з', '’': 'ъ',
};

/// Words that Cyrillic spells its own way.
const _words = {'email': 'имейл', 'scroll': 'скролл'};

final _keep = RegExp(
  r'\{\w+\}|https?://\S+|\b(?:FOKUS|PRO|SMS|Google Play|Google|Apple|App Store|Firebase Authentication|Firebase|'
  r'Screen Time|Instagram|YouTube|Telegram|Xiaomi|Oppo|Vivo|Android|iPhone|iOS)\b’?',
);
final _word = RegExp(r'\b(?:email|scroll)', caseSensitive: false);
final _letter = RegExp(r'o‘|g‘|sh|ch|ts(?=i)|yo(?!‘)|yu|ya|ye|[a-z]|(?<=[a-z])’', caseSensitive: false);

final _inWord = RegExp('[a-zA-Z‘’]');

String toCyrillic(String text) => text.splitMapJoin(_keep, onMatch: (m) => m[0]!, onNonMatch: _spell);

String _spell(String text) => text.splitMapJoin(
  _word,
  onMatch: (m) => _like(m[0]!, _words[m[0]!.toLowerCase()]!),
  onNonMatch: (rest) => rest.replaceAllMapped(_letter, (m) {
    final latin = m[0]!;
    final opens = latin.toLowerCase() == 'e' && (m.start == 0 || !_inWord.hasMatch(rest[m.start - 1]));
    return _like(latin, opens ? 'э' : _letters[latin.toLowerCase()] ?? latin);
  }),
);

String _like(String latin, String cyrillic) =>
    latin[0] == latin[0].toLowerCase() ? cyrillic : cyrillic[0].toUpperCase() + cyrillic.substring(1);

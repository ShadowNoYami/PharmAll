import 'dart:math' as math;

/// Утилиты для поиска, устойчивого к опечаткам: нормализация, исправление
/// раскладки клавиатуры (`rjyrjh` → `конкор`), транслитерация и расстояние Левенштейна.
abstract final class TextNormalizer {
  static const _qwerty = r"qwertyuiop[]asdfghjkl;'zxcvbnm,.`";
  static const _jcuken = 'йцукенгшщзхъфывапролджэячсмитьбюё';

  static const _translit = <String, String>{
    'shch': 'щ', 'sch': 'щ', 'yo': 'е', 'zh': 'ж', 'kh': 'х', 'ts': 'ц', 'ch': 'ч',
    'sh': 'ш', 'yu': 'ю', 'ya': 'я', 'a': 'а', 'b': 'б', 'v': 'в', 'g': 'г',
    'd': 'д', 'e': 'е', 'z': 'з', 'i': 'и', 'y': 'и', 'j': 'й', 'k': 'к', 'l': 'л',
    'm': 'м', 'n': 'н', 'o': 'о', 'p': 'п', 'r': 'р', 's': 'с', 't': 'т', 'u': 'у',
    'f': 'ф', 'h': 'х', 'c': 'к', 'w': 'в', 'x': 'кс', 'q': 'к',
  };

  /// Нижний регистр, `ё`→`е`, казахские буквы → ближайшие русские, лишние символы → пробел.
  static String normalize(String input) {
    var s = input.toLowerCase().trim();
    const kazakh = {
      'ё': 'е', 'ә': 'а', 'ғ': 'г', 'қ': 'к', 'ң': 'н', 'ө': 'о',
      'ұ': 'у', 'ү': 'у', 'һ': 'х', 'і': 'и',
    };
    kazakh.forEach((k, v) => s = s.replaceAll(k, v));
    s = s.replaceAll(RegExp(r'[^a-zа-я0-9\s]'), ' ');
    s = s.replaceAll(RegExp(r'\s+'), ' ');
    return s.trim();
  }

  static bool _isLatin(String s) => RegExp(r'^[a-z0-9\s\[\];,.`]+$').hasMatch(s);

  /// Текст набран в английской раскладке вместо русской.
  static String fixKeyboardLayout(String input) {
    final lower = input.toLowerCase();
    final buffer = StringBuffer();
    for (final ch in lower.split('')) {
      final idx = _qwerty.indexOf(ch);
      buffer.write(idx >= 0 ? _jcuken[idx] : ch);
    }
    return buffer.toString();
  }

  /// Латинская транслитерация: `konkor` → `конкор`.
  static String transliterate(String input) {
    var s = input.toLowerCase();
    final keys = _translit.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
    final buffer = StringBuffer();
    var i = 0;
    while (i < s.length) {
      var matched = false;
      for (final key in keys) {
        if (s.startsWith(key, i)) {
          buffer.write(_translit[key]);
          i += key.length;
          matched = true;
          break;
        }
      }
      if (!matched) {
        buffer.write(s[i]);
        i++;
      }
    }
    return buffer.toString();
  }

  /// Все варианты прочтения запроса: как есть, с исправленной раскладкой, транслитом.
  static List<String> queryVariants(String raw) {
    final base = normalize(raw);
    if (base.isEmpty) return const [];
    final variants = <String>{base};
    final rawLower = raw.toLowerCase().trim();
    if (_isLatin(rawLower)) {
      variants.add(normalize(fixKeyboardLayout(rawLower)));
      variants.add(normalize(transliterate(rawLower)));
    }
    return variants.where((v) => v.isNotEmpty).toList();
  }

  /// Классическое расстояние Левенштейна.
  static int levenshtein(String a, String b) {
    if (a == b) return 0;
    if (a.isEmpty) return b.length;
    if (b.isEmpty) return a.length;
    var prev = List<int>.generate(b.length + 1, (i) => i);
    var curr = List<int>.filled(b.length + 1, 0);
    for (var i = 1; i <= a.length; i++) {
      curr[0] = i;
      for (var j = 1; j <= b.length; j++) {
        final cost = a[i - 1] == b[j - 1] ? 0 : 1;
        curr[j] = math.min(math.min(curr[j - 1] + 1, prev[j] + 1), prev[j - 1] + cost);
      }
      final tmp = prev;
      prev = curr;
      curr = tmp;
    }
    return prev[b.length];
  }

  /// Похожесть 0..1 с учётом префикса (для автодополнения при неполном вводе).
  static double similarity(String query, String target) {
    if (query.isEmpty || target.isEmpty) return 0;
    if (target.startsWith(query)) return 1;
    if (target.contains(query)) return 0.9;
    // Сравниваем запрос с префиксом той же длины — так «каридомаг» найдёт «кардиомагнил».
    final prefix = target.length > query.length ? target.substring(0, query.length) : target;
    final dPrefix = levenshtein(query, prefix);
    final dFull = levenshtein(query, target);
    final d = math.min(dPrefix, dFull);
    final len = math.max(query.length, math.min(prefix.length, target.length));
    return 1 - d / len;
  }
}

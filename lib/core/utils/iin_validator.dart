/// Проверка ИИН (индивидуальный идентификационный номер РК, 12 цифр)
/// по официальному алгоритму контрольного разряда.
abstract final class IinValidator {
  static const _weights1 = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
  static const _weights2 = [3, 4, 5, 6, 7, 8, 9, 10, 11, 1, 2];

  static String normalize(String input) => input.replaceAll(RegExp(r'\D'), '');

  /// Возвращает текст ошибки или `null`, если ИИН корректен.
  static String? validate(String input) {
    final iin = normalize(input);
    if (iin.isEmpty) return 'Введите ИИН';
    if (iin.length != 12) return 'ИИН должен содержать 12 цифр, сейчас ${iin.length}';
    final digits = iin.split('').map(int.parse).toList();
    final month = digits[2] * 10 + digits[3];
    final day = digits[4] * 10 + digits[5];
    if (month < 1 || month > 12 || day < 1 || day > 31) {
      return 'Первые 6 цифр ИИН — дата рождения (ГГММДД). Проверьте их';
    }
    final check = checkDigit(digits.sublist(0, 11));
    if (check == null || check != digits[11]) {
      return 'Контрольная цифра не совпадает. Проверьте ИИН';
    }
    return null;
  }

  static bool isValid(String input) => validate(input) == null;

  /// Контрольный разряд для первых 11 цифр. `null` — номер не может быть выдан.
  static int? checkDigit(List<int> first11) {
    var sum = 0;
    for (var i = 0; i < 11; i++) {
      sum += first11[i] * _weights1[i];
    }
    var control = sum % 11;
    if (control == 10) {
      sum = 0;
      for (var i = 0; i < 11; i++) {
        sum += first11[i] * _weights2[i];
      }
      control = sum % 11;
      if (control == 10) return null;
    }
    return control;
  }

  /// `450312 4 00128` → `450312 400128` для удобного чтения.
  static String format(String input) {
    final iin = normalize(input);
    if (iin.length <= 6) return iin;
    return '${iin.substring(0, 6)} ${iin.substring(6)}';
  }
}

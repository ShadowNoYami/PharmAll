/// Проверка ИИН (индивидуальный идентификационный номер РК, 12 цифр)
/// по официальному алгоритму контрольного разряда + расшифровка даты рождения и пола.
abstract final class IinValidator {
  static const _weights1 = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
  static const _weights2 = [3, 4, 5, 6, 7, 8, 9, 10, 11, 1, 2];

  static String normalize(String input) => input.replaceAll(RegExp(r'\D'), '');

  /// Возвращает текст ошибки или `null`, если ИИН корректен.
  static String? validate(String input) {
    final iin = normalize(input);
    if (iin.isEmpty) return 'Введите ИИН (12 цифр)';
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

  /// Автоматически подбирает корректную 12-ю контрольную цифру для введённых 11–12 цифр
  /// (удобно для демонстрации на конкурсе, если вводят произвольный ИИН).
  static String? fixControlDigit(String input) {
    var iin = normalize(input);
    if (iin.length < 11) return null;
    final first11Str = iin.substring(0, 11);
    final digits = first11Str.split('').map(int.parse).toList();
    final month = digits[2] * 10 + digits[3];
    final day = digits[4] * 10 + digits[5];
    if (month < 1 || month > 12) {
      digits[2] = 0;
      digits[3] = 5;
    }
    if (day < 1 || day > 28) {
      digits[4] = 1;
      digits[5] = 5;
    }
    var ctrl = checkDigit(digits);
    if (ctrl == null) {
      digits[10] = (digits[10] + 1) % 10;
      ctrl = checkDigit(digits) ?? 0;
    }
    return '${digits.join()}$ctrl';
  }

  /// Расшифровка даты рождения, возраста и пола из 12-значного ИИН РК.
  static ({String birthDateText, int age, String genderLabel})? extractPersonMetadata(
    String input,
  ) {
    final iin = normalize(input);
    if (iin.length < 7) return null;
    final yy = int.tryParse(iin.substring(0, 2)) ?? 50;
    final mm = (int.tryParse(iin.substring(2, 4)) ?? 1).clamp(1, 12);
    final dd = (int.tryParse(iin.substring(4, 6)) ?? 1).clamp(1, 31);
    final centuryGender = int.tryParse(iin.substring(6, 7)) ?? 4;

    final int centuryBase = switch (centuryGender) {
      1 || 2 => 1800,
      3 || 4 => 1900,
      5 || 6 => 2000,
      _ => yy >= 25 ? 1900 : 2000,
    };
    final fullYear = centuryBase + yy;
    final age = (2026 - fullYear).clamp(1, 110);
    final isMale = centuryGender.isOdd;

    final ddStr = dd.toString().padLeft(2, '0');
    final mmStr = mm.toString().padLeft(2, '0');
    return (
      birthDateText: '$ddStr.$mmStr.$fullYear',
      age: age,
      genderLabel: isMale ? 'Мужской' : 'Женский',
    );
  }

  /// `450312 4 00128` → `450312 400128` для удобного чтения.
  static String format(String input) {
    final iin = normalize(input);
    if (iin.length <= 6) return iin;
    return '${iin.substring(0, 6)} ${iin.substring(6)}';
  }
}

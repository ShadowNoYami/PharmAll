/// Форматирование денег, дат и чисел для визуального отображения и для экранных дикторов.
library;

const String _nbsp = '\u00A0';

String _groupDigits(int value) {
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    final remaining = digits.length - i;
    buffer.write(digits[i]);
    if (remaining > 1 && remaining % 3 == 1) buffer.write(_nbsp);
  }
  return buffer.toString();
}

/// `3 150 ₸` (с неразрывными пробелами, чтобы цена не переносилась).
String formatTenge(int amount, {bool signed = false}) {
  final sign = amount < 0 ? '−' : (signed && amount > 0 ? '+' : '');
  return '$sign${_groupDigits(amount)}$_nbsp₸';
}

/// `3150 тенге` — без разделителей, чтобы TalkBack/VoiceOver прочитали число целиком.
String spokenTenge(int amount) {
  final value = amount.abs();
  final word = pluralRu(value, 'тенге', 'тенге', 'тенге');
  return '${amount < 0 ? 'минус ' : ''}$value $word';
}

/// Русская плюрализация: 1 минута, 2 минуты, 5 минут.
String pluralRu(int n, String one, String few, String many) {
  final mod10 = n % 10;
  final mod100 = n % 100;
  if (mod10 == 1 && mod100 != 11) return one;
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return few;
  return many;
}

String minutesLabel(int minutes) =>
    '$minutes ${pluralRu(minutes, 'минута', 'минуты', 'минут')}';

String itemsLabel(int count) =>
    '$count ${pluralRu(count, 'позиция', 'позиции', 'позиций')}';

String packsLabel(int count) =>
    '$count ${pluralRu(count, 'упаковка', 'упаковки', 'упаковок')}';

const _monthsShort = [
  'янв', 'фев', 'мар', 'апр', 'мая', 'июн', 'июл', 'авг', 'сен', 'окт', 'ноя', 'дек',
];
const _monthsNominative = [
  'январь', 'февраль', 'март', 'апрель', 'май', 'июнь',
  'июль', 'август', 'сентябрь', 'октябрь', 'ноябрь', 'декабрь',
];
const _monthsGenitive = [
  'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
  'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
];

/// `03.2028`
String formatExpiry(DateTime date) =>
    '${date.month.toString().padLeft(2, '0')}.${date.year}';

/// `март 2028 года`
String spokenExpiry(DateTime date) =>
    '${_monthsNominative[date.month - 1]} ${date.year} года';

/// `21 окт, 18:30`
String formatDateTimeShort(DateTime d) =>
    '${d.day} ${_monthsShort[d.month - 1]}, ${formatTime(d)}';

/// `21 октября`
String formatDayMonth(DateTime d) => '${d.day} ${_monthsGenitive[d.month - 1]}';

String formatTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// «только что», «3 минуты назад».
String formatAgo(Duration age) {
  final minutes = age.inMinutes;
  if (minutes < 1) return 'только что';
  if (minutes < 60) return '${minutesLabel(minutes)} назад';
  final hours = age.inHours;
  return '$hours ${pluralRu(hours, 'час', 'часа', 'часов')} назад';
}

String formatDistance(double km) => km < 1
    ? '${(km * 1000).round()}$_nbspм'
    : '${km.toStringAsFixed(1).replaceAll('.', ',')}$_nbspкм';

String spokenDistance(double km) => km < 1
    ? '${(km * 1000).round()} метров'
    : '${km.toStringAsFixed(1).replaceAll('.', ',')} километра';

import '../../utils/formatters.dart';

/// Лекарственный препарат из Государственного реестра ЛС РК
/// с подробным человекопонятным описанием (что делает, для чего, когда и как принимать).
class Drug {
  const Drug({
    required this.id,
    required this.tradeName,
    required this.inn,
    required this.dosage,
    required this.form,
    required this.packSize,
    required this.manufacturer,
    required this.country,
    required this.category,
    required this.isRx,
    required this.isOriginal,
    required this.registrationNumber,
    required this.expiryDate,
    required this.usage,
    required this.description,
    this.shortSummary = '',
    this.whatItDoes = '',
    this.indications = const [],
    this.whenToTake = '',
    this.howToTake = '',
    this.mealRelation = '',
    this.timeOfDay = const [],
    this.warnings = const [],
    this.synonyms = const [],
  });

  final String id;

  /// Торговое наименование: «Конкор».
  final String tradeName;

  /// МНН — международное непатентованное наименование (действующее вещество): «Бисопролол».
  final String inn;

  /// «5 мг»
  final String dosage;

  /// «таблетки, покрытые оболочкой»
  final String form;
  final int packSize;
  final String manufacturer;
  final String country;
  final String category;

  /// Рецептурный препарат.
  final bool isRx;

  /// Оригинальный препарат (бренд) или дженерик.
  final bool isOriginal;

  /// Номер регистрационного удостоверения РК — подтверждает сертификацию.
  final String registrationNumber;

  /// Срок годности текущей партии.
  final DateTime expiryDate;

  /// Краткая схема приёма («По 1 таблетке утром»).
  final String usage;

  /// Краткое описание.
  final String description;

  /// Очень короткое понятное назначение для карточки в списке («От повышенного давления и частого пульса»).
  final String shortSummary;

  /// Что делает препарат простыми словами (как работает в организме).
  final String whatItDoes;

  /// Для чего применяется — список симптомов и заболеваний понятным языком.
  final List<String> indications;

  /// Когда принимать (утром/днём/вечером, до или после еды).
  final String whenToTake;

  /// Как правильно принимать (чем запивать, курс, важные детали).
  final String howToTake;

  /// Связь с приёмом пищи («После еды», «Утром натощак», «Во время еды», «Независимо от еды»).
  final String mealRelation;

  /// Метки времени суток: `morning`, `afternoon`, `evening`, `as_needed`.
  final List<String> timeOfDay;

  /// Важные предупреждения и противопоказания простым языком.
  final List<String> warnings;

  /// Синонимы и частые варианты написания для поиска.
  final List<String> synonyms;

  String get displayName => '$tradeName $dosage';
  String get packLabel => '$form, №$packSize';
  String get rxLabel => isRx ? 'По рецепту' : 'Без рецепта';

  /// Понятное краткое назначение (если `shortSummary` не задан — возвращает `description`).
  String get humanPurpose => shortSummary.isNotEmpty ? shortSummary : description;

  /// Подробное объяснение «Что делает препарат».
  String get humanWhatItDoes => whatItDoes.isNotEmpty ? whatItDoes : description;

  /// Подробное объяснение «Когда принимать».
  String get humanWhenToTake => whenToTake.isNotEmpty ? whenToTake : usage;

  /// Подробное объяснение «Как принимать».
  String get humanHowToTake => howToTake.isNotEmpty ? howToTake : usage;

  /// Препараты взаимозаменяемы (дженерики): то же МНН и та же дозировка.
  bool isInterchangeableWith(Drug other) =>
      other.id != id && other.inn.toLowerCase() == inn.toLowerCase() && other.dosage == dosage;

  /// Полная фраза для экранного диктора (TalkBack / VoiceOver).
  String semanticLabel({int? minPrice}) {
    final parts = <String>[
      tradeName,
      'дозировка $dosage',
      humanPurpose,
      '$form, $packSize штук',
      'действующее вещество: $inn',
      'когда принимать: $humanWhenToTake',
      if (minPrice != null) 'минимальная цена ${spokenTenge(minPrice)}',
      'годен до ${spokenExpiry(expiryDate)}',
      isRx ? 'нужен рецепт врача' : 'отпускается без рецепта',
    ];
    return parts.join('. ');
  }

  factory Drug.fromJson(Map<String, dynamic> json) => Drug(
        id: json['id'] as String,
        tradeName: json['tradeName'] as String,
        inn: json['inn'] as String,
        dosage: json['dosage'] as String,
        form: json['form'] as String,
        packSize: json['packSize'] as int,
        manufacturer: json['manufacturer'] as String,
        country: json['country'] as String,
        category: json['category'] as String,
        isRx: json['isRx'] as bool,
        isOriginal: json['isOriginal'] as bool,
        registrationNumber: json['registrationNumber'] as String,
        expiryDate: DateTime.parse('${json['expiry']}-01'),
        usage: json['usage'] as String,
        description: json['description'] as String,
        shortSummary: (json['shortSummary'] as String?) ?? '',
        whatItDoes: (json['whatItDoes'] as String?) ?? '',
        indications:
            (json['indications'] as List<dynamic>? ?? const []).cast<String>(),
        whenToTake: (json['whenToTake'] as String?) ?? '',
        howToTake: (json['howToTake'] as String?) ?? '',
        mealRelation: (json['mealRelation'] as String?) ?? '',
        timeOfDay:
            (json['timeOfDay'] as List<dynamic>? ?? const []).cast<String>(),
        warnings:
            (json['warnings'] as List<dynamic>? ?? const []).cast<String>(),
        synonyms:
            (json['synonyms'] as List<dynamic>? ?? const []).cast<String>(),
      );

  @override
  bool operator ==(Object other) => other is Drug && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

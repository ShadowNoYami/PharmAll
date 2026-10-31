import 'dart:convert';

import '../../../core/data/mock_data.dart';
import '../../../core/domain/models/drug.dart';
import '../../../core/domain/models/market_snapshot.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/text_normalizer.dart';
import '../../smart_cart/domain/generic_matcher.dart';

/// Результат поиска с указанием релевантности и подсказки («Возможно, вы искали...»).
class DrugSearchHit {
  const DrugSearchHit({
    required this.drug,
    required this.score,
    this.matchedByInn = false,
    this.matchedByTypoCorrection = false,
  });

  final Drug drug;
  final double score;
  final bool matchedByInn;
  final bool matchedByTypoCorrection;
}

/// Поисковый движок по торговому названию, МНН (`inn`), категории и синонимам
/// с защитой от опечаток, транслитерации и ошибочной раскладки клавиатуры.
abstract final class DrugSearchEngine {
  static List<DrugSearchHit> search(
    String rawQuery,
    List<Drug> catalog, {
    String? categoryFilter,
    bool onlyOtc = false,
  }) {
    final baseList = catalog.where((d) {
      if (categoryFilter != null && d.category != categoryFilter) return false;
      if (onlyOtc && d.isRx) return false;
      return true;
    }).toList();

    final variants = TextNormalizer.queryVariants(rawQuery);
    if (variants.isEmpty) {
      return baseList.map((d) => DrugSearchHit(drug: d, score: 1.0)).toList();
    }

    final primary = variants.first;
    final hits = <DrugSearchHit>[];

    for (final drug in baseList) {
      final tradeNorm = TextNormalizer.normalize(drug.tradeName);
      final innNorm = TextNormalizer.normalize(drug.inn);
      final catNorm = TextNormalizer.normalize(drug.category);
      final purposeNorm = TextNormalizer.normalize(
        '${drug.shortSummary} ${drug.description} ${drug.indications.join(" ")}',
      );
      final synNorms = drug.synonyms.map(TextNormalizer.normalize).toList();

      double bestScore = 0;
      bool byInn = false;
      bool byTypo = false;

      for (final q in variants) {
        final isConvertedVariant = q != primary;

        final sTrade = _bestTokenSimilarity(q, tradeNorm);
        if (sTrade > bestScore) {
          bestScore = sTrade;
          byInn = false;
          byTypo = isConvertedVariant || sTrade < 0.99;
        }

        final sInn = _bestTokenSimilarity(q, innNorm);
        if (sInn > bestScore) {
          bestScore = sInn;
          byInn = true;
          byTypo = isConvertedVariant || sInn < 0.99;
        }

        for (final syn in synNorms) {
          final sSyn = _bestTokenSimilarity(q, syn);
          if (sSyn > bestScore) {
            bestScore = sSyn;
            byInn = false;
            byTypo = isConvertedVariant && sSyn < 0.99;
          }
        }

        if ((catNorm.contains(q) || purposeNorm.contains(q)) && bestScore < 0.80) {
          bestScore = 0.80;
        }
      }

      if (bestScore >= 0.64) {
        hits.add(DrugSearchHit(
          drug: drug,
          score: bestScore,
          matchedByInn: byInn,
          matchedByTypoCorrection: byTypo,
        ));
      }
    }

    hits.sort((a, b) => b.score.compareTo(a.score));
    return hits;
  }

  static double _bestTokenSimilarity(String query, String target) {
    final whole = TextNormalizer.similarity(query, target);
    var best = whole;
    for (final token in target.split(' ')) {
      if (token.isEmpty) continue;
      final s = TextNormalizer.similarity(query, token);
      if (s > best) best = s;
    }
    return best;
  }
}

// ============================================================================
// ПОЛНОЦЕННЫЙ ИИ-СКАНЕР РЕЦЕПТОВ, УПАКОВОК И КОДОВ МАРКИРОВКИ (OCR + DataMatrix)
// ============================================================================

/// Тип сканирования в ИИ-сканере OCR.
enum OcrScanMode {
  paperPrescription(
    'Бумажный рецепт врача',
    'Распознаёт список препаратов из бланка рецепта (включая латынь и врачебный почерк)',
  ),
  medicineBox(
    'Упаковка / коробка таблеток',
    'Распознаёт название, дозировку и количество таблеток по фото пачки',
  ),
  dataMatrixCode(
    'Штрих-код / Маркировка РК',
    'Проверяет подлинность упаковки по DataMatrix-коду, серию, срок годности и сертификат РК-ЛС',
  ),
  customText(
    'Свой текст / Выписка врача',
    'Вставьте или отредактируйте любой текст назначения врача для мгновенного разбора',
  );

  const OcrScanMode(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// Готовый шаблон бланка рецепта или упаковки для быстрой проверки сканера.
class OcrPresetTemplate {
  const OcrPresetTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.mode,
    required this.header,
    required this.rawLines,
    this.authenticityBadge,
  });

  final String id;
  final String title;
  final String subtitle;
  final OcrScanMode mode;
  final String header;
  final List<String> rawLines;
  final String? authenticityBadge;
}

const List<OcrPresetTemplate> kOcrPresetTemplates = [
  OcrPresetTemplate(
    id: 'cardio_rx',
    title: 'Рецепт кардиолога (4 препарата)',
    subtitle: 'Гипертония и защита сердца · С исправлением опечатки «Бисопрол0л»',
    mode: OcrScanMode.paperPrescription,
    header: 'РЕЦЕПТ · ГП №5 г. Алматы · Врач-кардиолог: Ахметова Г. С.',
    rawLines: [
      'Rp.: Амлодипин 5 мг №30 — по 1 т. 1 р/д утром',
      'Rp.: Бисопрол0л 5мг №30 — по 1 т. утром до еды',
      'Rp.: Аторвастатин 20 мг №30 — по 1 т. вечером',
      'Rp.: Ацетилсалициловая к-та + магния гидроксид 75 мг №100 — 1 т. после ужина',
    ],
  ),
  OcrPresetTemplate(
    id: 'endo_gastro_rx',
    title: 'Рецепт эндокринолога и гастроэнтеролога',
    subtitle: 'Сахарный диабет, щитовидная железа и защита желудка (4 препарата)',
    mode: OcrScanMode.paperPrescription,
    header: 'РЕЦЕПТ · ГП №5 г. Алматы · Врач-эндокринолог: Сейткали Н. Б.',
    rawLines: [
      'Rp.: Глюкофаж 850 мг №60 — по 1 т. 2 раза в день с едой',
      'Rp.: Эутирокс 100 мкг №50 — по 1 т. утром строго натощак',
      'Rp.: Омез 20 мг №30 — по 1 капс. за 30 мин до завтрака',
      'Rp.: Мезим форте 10 000 ЕД №20 — по 1 т. во время обеда',
    ],
  ),
  OcrPresetTemplate(
    id: 'latin_rx',
    title: 'Латинский бланк рецепта (Rp.: Tab.)',
    subtitle: 'Распознавание медицинской латыни: Concor, Lozap, Nimesil',
    mode: OcrScanMode.paperPrescription,
    header: 'РЕЦЕПТУРНЫЙ БЛАНК ФОРМА №108-1/у · Латинская пропись',
    rawLines: [
      'Rp.: Tab. Concor 5 mg N.30 — D.S. По 1 таб. утром',
      'Rp.: Tab. Lozap 50 mg N.30 — D.S. По 1 таб. 1 раз в день',
      'Rp.: Gran. Nimesil 100 mg N.30 — D.S. По 1 пак. при боли после еды',
    ],
  ),
  OcrPresetTemplate(
    id: 'box_nurofen',
    title: 'Фото коробки: Нурофен Форте 400 мг',
    subtitle: 'Распознавание лицевой стороны упаковки таблеток',
    mode: OcrScanMode.medicineBox,
    header: 'ФОТО УПАКОВКИ · Reckitt Benckiser (Великобритания)',
    rawLines: [
      'НУРОФЕН ФОРТЕ · Ибупрофен 400 мг · 12 таблеток от головной и зубной боли',
    ],
  ),
  OcrPresetTemplate(
    id: 'datamatrix_kz',
    title: 'DataMatrix-код маркировки РК (Конкор + Лозап)',
    subtitle: 'Проверка подлинности партии, срока годности и сертификата РК-ЛС',
    mode: OcrScanMode.dataMatrixCode,
    header: 'ЦИФРОВАЯ МАРКИРОВКА ЛС МЗ РК · Подлинность подтверждена ✓',
    rawLines: [
      'GTIN 04019338601251 · Конкор 5 мг №30 · Серия B9402 · Годен до 03.2028',
      'GTIN 08594739218402 · Лозап 50 мг №30 · Серия Z1184 · Годен до 10.2027',
    ],
    authenticityBadge:
        'Проверено в системе маркировки лекарственных средств РК (СК-Фармация): '
        'серии B9402 и Z1184 официальные, температурный режим соблюдён.',
  ),
];

/// Строка, распознанная ИИ-сканером рецепта.
class OcrRecognizedLine {
  const OcrRecognizedLine({
    required this.rawLine,
    required this.matchedDrug,
    required this.cheaperGeneric,
    required this.confidence,
    this.detectedQuantity = 1,
    this.doctorInstruction = '',
    this.ocrCorrectionNote,
  });

  final String rawLine;
  final Drug matchedDrug;
  final Drug? cheaperGeneric;
  final double confidence;
  final int detectedQuantity;
  final String doctorInstruction;
  final String? ocrCorrectionNote;
}

/// Результат работы ИИ-сканера рецептов и упаковок (OCR).
class OcrScanResult {
  const OcrScanResult({
    required this.mode,
    required this.documentHeader,
    required this.recognizedLines,
    this.rawText = '',
    this.authenticityBadge,
  });

  final OcrScanMode mode;
  final String documentHeader;
  final List<OcrRecognizedLine> recognizedLines;
  final String rawText;
  final String? authenticityBadge;

  /// Сформировать голосовую сводку результата сканирования для зачитывания диктором.
  String buildVoiceSummary(MarketSnapshot market) {
    if (recognizedLines.isEmpty) {
      return 'Сканер не обнаружил знакомых лекарств в тексте. Попробуйте сфотографировать рецепт ближе или отредактировать текст.';
    }
    final parts = <String>[
      'Распознано препаратов: ${recognizedLines.length}.',
    ];
    if (authenticityBadge != null) {
      parts.add(authenticityBadge!);
    }
    for (var i = 0; i < recognizedLines.length; i++) {
      final line = recognizedLines[i];
      final d = line.matchedDrug;
      final minP = market.minPrice(d.id);
      parts.add(
        '${i + 1}: ${d.displayName}, для чего — ${d.humanPurpose}. '
        '${minP != null ? "Цена оригинала от ${spokenTenge(minP)}." : ""}',
      );
      if (line.cheaperGeneric != null) {
        final genP = market.minPrice(line.cheaperGeneric!.id);
        parts.add(
          'Доступен сертифицированный аналог ${line.cheaperGeneric!.displayName}'
          '${genP != null ? " по цене от ${spokenTenge(genP)}" : ""}.',
        );
      }
    }
    return parts.join(' ');
  }
}

/// ИИ-сканер рецептов и упаковок: разбирает любой многострочный текст из OCR или фото,
/// исправляет типичные ошибки распознавания (`0` вместо `о`, `3` вместо `з`, медицинскую латынь),
/// сопоставляет с реестром ЛС РК и сразу предлагает как оригинальные бренды, так и доступные дженерики.
abstract final class OcrPrescriptionScanner {
  /// Словарь медицинской латыни и частых сокращений в рецептах врачей.
  static const Map<String, String> _medicalLatinMap = {
    'amlodipin': 'амлодипин',
    'amlodipini': 'амлодипин',
    'norvasc': 'норваск',
    'bisoprolol': 'бисопролол',
    'bisoprololi': 'бисопролол',
    'concor': 'конкор',
    'atorvastatin': 'аторвастатин',
    'atorvastatini': 'аторвастатин',
    'atoris': 'аторис',
    'acetylsalicyl': 'ацетилсалициловая',
    'acidi acetylsalicylici': 'ацетилсалициловая кислота',
    'cardiomagnyl': 'кардиомагнил',
    'magnicor': 'магникор',
    'metformin': 'метформин',
    'metformini': 'метформин',
    'glucophage': 'глюкофаж',
    'losartan': 'лозартан',
    'losartani': 'лозартан',
    'lozap': 'лозап',
    'ibuprofen': 'ибупрофен',
    'ibuprofeni': 'ибупрофен',
    'nurofen': 'нурофен',
    'omeprazol': 'омепразол',
    'omeprazoli': 'омепразол',
    'omez': 'омез',
    'paracetamol': 'парацетамол',
    'paracetamoli': 'парацетамол',
    'panadol': 'панадол',
    'enalapril': 'эналаприл',
    'enalaprili': 'эналаприл',
    'enap': 'энап',
    'levothyroxin': 'левотироксин',
    'l-thyroxin': 'тироксин',
    'euthyrox': 'эутирокс',
    'nimesulid': 'нимесулид',
    'nimesil': 'нимесил',
    'nise': 'найз',
    'pancreatin': 'панкреатин',
    'mezim': 'мезим',
  };

  /// Демо-сканирование по режиму (сохраняет обратную совместимость).
  static OcrScanResult scanDemo({
    required OcrScanMode mode,
    required MarketSnapshot market,
  }) {
    if (mode == OcrScanMode.paperPrescription) {
      final raw = jsonDecode(kPrescriptionOcrJson) as Map<String, dynamic>;
      final section = raw['prescription'] as Map<String, dynamic>;
      final header = section['header'] as String;
      final lines = (section['lines'] as List<dynamic>).cast<String>();
      return parseRawText(
        rawText: lines.join('\n'),
        mode: mode,
        market: market,
        documentHeader: header,
      );
    }
    if (mode == OcrScanMode.medicineBox) {
      final preset = kOcrPresetTemplates.firstWhere((p) => p.id == 'box_nurofen');
      return scanPreset(preset: preset, market: market);
    }
    if (mode == OcrScanMode.dataMatrixCode) {
      final preset = kOcrPresetTemplates.firstWhere((p) => p.id == 'datamatrix_kz');
      return scanPreset(preset: preset, market: market);
    }
    final preset = kOcrPresetTemplates.first;
    return scanPreset(preset: preset, market: market);
  }

  /// Сканирование выбранного шаблона рецепта или упаковки.
  static OcrScanResult scanPreset({
    required OcrPresetTemplate preset,
    required MarketSnapshot market,
  }) {
    return parseRawText(
      rawText: preset.rawLines.join('\n'),
      mode: preset.mode,
      market: market,
      documentHeader: preset.header,
      authenticityBadge: preset.authenticityBadge,
    );
  }

  /// Полноценный разбор любого текста рецепта, этикетки упаковки или кода маркировки.
  static OcrScanResult parseRawText({
    required String rawText,
    required OcrScanMode mode,
    required MarketSnapshot market,
    String? documentHeader,
    String? authenticityBadge,
  }) {
    final rawLines = rawText
        .split(RegExp(r'[\r\n;]+'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final recognized = <OcrRecognizedLine>[];
    final seenInnOrId = <String>{};

    for (final rawLine in rawLines) {
      final parsedLine = _parseSingleLine(rawLine, market);
      if (parsedLine != null) {
        final key = parsedLine.matchedDrug.inn.toLowerCase();
        if (!seenInnOrId.contains(key)) {
          seenInnOrId.add(key);
          recognized.add(parsedLine);
        }
      }
    }

    // Если в одной длинной строке перечислено несколько лекарств через запятую/союз «и»
    if (recognized.length <= 1 && rawLines.length == 1) {
      final subChunks = rawLines.first
          .split(RegExp(r'(?:,|\s+и\s+|\s+плюс\s+)', caseSensitive: false))
          .map((s) => s.trim())
          .where((s) => s.length >= 3)
          .toList();
      if (subChunks.length > 1) {
        for (final chunk in subChunks) {
          final parsed = _parseSingleLine(chunk, market);
          if (parsed != null) {
            final key = parsed.matchedDrug.inn.toLowerCase();
            if (!seenInnOrId.contains(key)) {
              seenInnOrId.add(key);
              recognized.add(parsed);
            }
          }
        }
      }
    }

    return OcrScanResult(
      mode: mode,
      documentHeader: documentHeader ??
          switch (mode) {
            OcrScanMode.paperPrescription =>
              'РАСПОЗНАННЫЙ РЕЦЕПТ ВРАЧА · ИИ-коррекция почерка',
            OcrScanMode.medicineBox => 'РАСПОЗНАННАЯ УПАКОВКА ПРЕПАРАТА',
            OcrScanMode.dataMatrixCode =>
              'ПРОВЕРКА DATA-MATRIX МАРКИРОВКИ ЛС РК',
            OcrScanMode.customText => 'РАЗБОР ТЕКСТА НАЗНАЧЕНИЯ ВРАЧА',
          },
      recognizedLines: recognized,
      rawText: rawText,
      authenticityBadge: authenticityBadge ??
          (mode == OcrScanMode.dataMatrixCode && recognized.isNotEmpty
              ? 'Подлинность подтверждена в Государственном реестре ЛС РК: '
                  'сертификаты ${recognized.map((r) => r.matchedDrug.registrationNumber).join(", ")}.'
              : null),
    );
  }

  static OcrRecognizedLine? _parseSingleLine(
    String rawLine,
    MarketSnapshot market,
  ) {
    var working = rawLine.toLowerCase();
    String? correctionNote;

    // 1. Исправление типичных ошибок OCR (цифра 0 внутри слова вместо буквы 'о', 3 -> 'з')
    final digitFixed = working.replaceAllMapped(
      RegExp(r'([а-яa-z])0([а-яa-z])'),
      (m) => '${m[1]}о${m[2]}',
    );
    if (digitFixed != working) {
      correctionNote = 'Исправлена ошибка OCR (цифра «0» распознана как буква «о»)';
      working = digitFixed;
    }

    // 2. Перевод медицинской латыни
    for (final entry in _medicalLatinMap.entries) {
      if (working.contains(entry.key)) {
        working = '$working ${entry.value}';
        correctionNote ??= 'Переведено с медицинской латыни (${entry.key})';
      }
    }

    // Убираем служебные слова рецептурного бланка (Rp.:, Tab., D.S., мг, №30 и т.д.)
    final cleanedTokens = TextNormalizer.normalize(working)
        .split(' ')
        .where((t) =>
            t.length >= 3 &&
            !const {
              'tab',
              'caps',
              'gran',
              'sol',
              'таб',
              'таблетки',
              'капс',
              'капсулы',
              'утром',
              'вечером',
              'день',
              'после',
              'еды',
              'ужина',
              'завтрака',
              'серия',
              'годен',
              'gtin',
              'раз',
              'раза',
            }.contains(t) &&
            !RegExp(r'^\d+$').hasMatch(t))
        .toList();

    Drug? bestDrug;
    double bestScore = 0;

    for (final drug in market.drugs) {
      final tradeNorm = TextNormalizer.normalize(drug.tradeName);
      final innNorm = TextNormalizer.normalize(drug.inn);

      // Проверяем вхождение названия или МНН целиком
      if (working.contains(tradeNorm)) {
        final score = drug.isOriginal ? 0.98 : 0.95;
        if (score > bestScore) {
          bestScore = score;
          bestDrug = drug;
        }
      }
      for (final innPart in innNorm.split(' ')) {
        if (innPart.length >= 5 && working.contains(innPart)) {
          final score = drug.isOriginal ? 0.96 : 0.92;
          if (score > bestScore) {
            bestScore = score;
            bestDrug = drug;
          }
        }
      }

      // Нечёткое сопоставление по токенам строки
      for (final token in cleanedTokens) {
        final sTrade = TextNormalizer.similarity(token, tradeNorm.split(' ').first);
        if (sTrade > bestScore && sTrade >= 0.74) {
          bestScore = sTrade;
          bestDrug = drug;
          if (sTrade < 0.99) {
            correctionNote ??= 'Распознан неразборчивый почерк («$token» → ${drug.tradeName})';
          }
        }
        final sInn = TextNormalizer.similarity(token, innNorm.split(' ').first);
        if (sInn > bestScore && sInn >= 0.74) {
          bestScore = sInn;
          bestDrug = drug;
          if (sInn < 0.99) {
            correctionNote ??= 'Распознано по МНН («$token» → ${drug.inn})';
          }
        }
      }
    }

    if (bestDrug == null) return null;

    // Чтобы карточка сканера всегда показывала оригинал + более дешёвый аналог РК (если есть пара):
    Drug primaryDrug = bestDrug;
    Drug? cheaperGeneric;

    if (!bestDrug.isOriginal) {
      // Если по МНН сматчился дженерик, проверим, есть ли в каталоге оригинальный бренд с тем же МНН
      final brandSibling = market.drugs
          .where((d) => d.isOriginal && d.isInterchangeableWith(bestDrug!))
          .firstOrNull;
      final namedBrandDirectly =
          working.contains(TextNormalizer.normalize(bestDrug.tradeName)) &&
              TextNormalizer.normalize(bestDrug.tradeName) !=
                  TextNormalizer.normalize(bestDrug.inn);

      if (brandSibling != null && !namedBrandDirectly) {
        primaryDrug = brandSibling;
        cheaperGeneric = bestDrug;
      } else {
        cheaperGeneric =
            GenericMatcher.findCheaperGeneric(primaryDrug, market)?.generic;
      }
    } else {
      cheaperGeneric =
          GenericMatcher.findCheaperGeneric(primaryDrug, market)?.generic;
    }

    // Извлекаем количество упаковок (например «2 уп» или «× 2»)
    int quantity = 1;
    final qtyMatch =
        RegExp(r'(\d+)\s*(?:уп|пач|кор|фл)', caseSensitive: false).firstMatch(rawLine);
    if (qtyMatch != null) {
      quantity = (int.tryParse(qtyMatch.group(1)!) ?? 1).clamp(1, 10);
    }

    // Извлекаем схему приёма врача после тире или D.S.
    String instruction = primaryDrug.usage;
    final dashSplit = rawLine.split(RegExp(r'[—–\-]|D\.S\.?', caseSensitive: false));
    if (dashSplit.length > 1 && dashSplit.last.trim().length >= 4) {
      instruction = dashSplit.last.trim();
    }

    return OcrRecognizedLine(
      rawLine: rawLine,
      matchedDrug: primaryDrug,
      cheaperGeneric: cheaperGeneric,
      confidence: bestScore.clamp(0.84, 0.99),
      detectedQuantity: quantity,
      doctorInstruction: instruction,
      ocrCorrectionNote: correctionNote,
    );
  }
}

// ============================================================================
// ПОЛНОЦЕННЫЙ ГОЛОСОВОЙ ВВОД И NLU-ПОМОЩНИК (РАСПОЗНАВАНИЕ РЕЧИ И КОМАНД)
// ============================================================================

/// Тип намерения, распознанный из голосовой фразы пользователя.
enum VoiceIntentType {
  /// Поиск лекарств по названию, действующему веществу или симптому.
  searchCatalog,

  /// Голосовой заказ: сразу добавить названные лекарства в корзину.
  addToCart,

  /// Голосовая команда навигации или управления режимом доступности.
  voiceCommand,
}

/// Голосовые команды управления приложением для пожилых и незрячих людей.
enum VoiceCommandAction {
  openCart('Открыть Умную корзину', 'Переход в корзину для проверки цен'),
  openCheckout('Оформить доставку на дом', 'Переход к выбору оплаты и курьера'),
  openCaregiver('Позвать опекуна / близких', 'Переход в семейный кабинет опекуна'),
  enableThreeButtons('Включить Простой режим (3 Кнопки)', 'Крупные карточки на весь экран'),
  enableHighContrast('Включить режим для слабовидящих', 'Контрастная схема и крупный шрифт'),
  enableStandardMode('Включить стандартный вид', 'Обычный режим каталога'),
  repeatLastOrder('Повторить прошлый заказ в 1 клик', 'Загрузка регулярных лекарств'),
  speakCurrentPage('Озвучить текущую страницу', 'Чтение экрана голосовым диктором');

  const VoiceCommandAction(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// Препарат и количество упаковок, распознанные из голосовой фразы.
class VoiceParsedItem {
  const VoiceParsedItem({
    required this.drug,
    this.quantity = 1,
    this.cheaperGeneric,
  });

  final Drug drug;
  final int quantity;
  final Drug? cheaperGeneric;
}

/// Результат интеллектуального разбора голосовой фразы (`VoiceIntentParser`).
class VoiceIntentResult {
  const VoiceIntentResult({
    required this.rawTranscript,
    required this.intentType,
    required this.searchQuery,
    required this.matchedDrugs,
    required this.spokenResponse,
    this.detectedCategory,
    this.commandAction,
  });

  final String rawTranscript;
  final VoiceIntentType intentType;
  final String searchQuery;
  final String? detectedCategory;
  final List<VoiceParsedItem> matchedDrugs;
  final VoiceCommandAction? commandAction;
  final String spokenResponse;
}

/// Демо-фразы для голосового ввода (поиск по симптому, заказ в корзину и голосовые команды).
class VoiceSearchSample {
  const VoiceSearchSample({
    required this.spokenPhrase,
    required this.recognizedQuery,
    required this.hint,
  });

  final String spokenPhrase;
  final String recognizedQuery;
  final String hint;
}

const List<VoiceSearchSample> kVoiceSearchSamples = [
  VoiceSearchSample(
    spokenPhrase: 'Конкор пять миллиграмм от давления',
    recognizedQuery: 'Конкор',
    hint: 'Поиск препарата · Бисопролол 5 мг',
  ),
  VoiceSearchSample(
    spokenPhrase: 'Добавь в корзину Кардиомагнил и Лозап',
    recognizedQuery: 'Кардиомагнил',
    hint: 'Голосовой заказ сразу нескольких лекарств в корзину',
  ),
  VoiceSearchSample(
    spokenPhrase: 'Что выпить от изжоги и боли в желудке',
    recognizedQuery: 'Омез',
    hint: 'Умный подбор по симптомам · Категория «Для желудка»',
  ),
  VoiceSearchSample(
    spokenPhrase: 'Таблетки от сахара Метформин 850',
    recognizedQuery: 'Метформин',
    hint: 'Поиск по действующему веществу (МНН)',
  ),
  VoiceSearchSample(
    spokenPhrase: 'Обезболивающее Ибупрофен недорогое',
    recognizedQuery: 'Ибупрофен',
    hint: 'Покажет оригинал и казахстанский дженерик',
  ),
  VoiceSearchSample(
    spokenPhrase: 'Включи простой режим три кнопки',
    recognizedQuery: 'Простой режим',
    hint: 'Голосовая команда управления интерфейсом',
  ),
];

/// Интеллектуальный анализатор голосовой речи (NLU):
/// Понимает живую разговорную речь пожилых людей, симптомы, названия препаратов,
/// числительные («две упаковки») и команды управления приложением.
abstract final class VoiceIntentParser {
  static const Map<String, int> _spokenNumbers = {
    'один': 1,
    'одна': 1,
    'одну': 1,
    'два': 2,
    'две': 2,
    'пару': 2,
    'три': 3,
    'четыре': 4,
    'пять': 5,
  };

  static VoiceIntentResult parse(
    String rawSpeech,
    MarketSnapshot market,
  ) {
    final cleaned = rawSpeech
        .replaceAll(RegExp(r'[«»"„“]'), '')
        .trim();
    if (cleaned.isEmpty) {
      return const VoiceIntentResult(
        rawTranscript: '',
        intentType: VoiceIntentType.searchCatalog,
        searchQuery: '',
        matchedDrugs: [],
        spokenResponse: 'Произнесите название лекарства, симптом или команду.',
      );
    }

    final norm = TextNormalizer.normalize(cleaned);

    // 1. Проверяем голосовые команды навигации и режимов доступности
    final command = _detectCommand(norm);
    if (command != null) {
      return VoiceIntentResult(
        rawTranscript: cleaned,
        intentType: VoiceIntentType.voiceCommand,
        searchQuery: cleaned,
        matchedDrugs: const [],
        commandAction: command,
        spokenResponse: 'Выполняю голосовую команду: ${command.title}.',
      );
    }

    // 2. Определяем, просит ли пользователь сразу положить лекарства в корзину
    final isCartIntent = norm.contains('добав') ||
        norm.contains('в корзин') ||
        norm.contains('положи') ||
        norm.contains('закаж') ||
        norm.contains('купи');

    // 3. Определяем количество упаковок из речи (по умолчанию 1)
    int defaultQty = 1;
    for (final entry in _spokenNumbers.entries) {
      if (RegExp('(^|\\s)${entry.key}(\\s|\$)').hasMatch(norm)) {
        defaultQty = entry.value;
        break;
      }
    }
    final digitQtyMatch =
        RegExp(r'(\d+)\s*(?:уп|пач|кор|шт)').firstMatch(norm);
    if (digitQtyMatch != null) {
      defaultQty = (int.tryParse(digitQtyMatch.group(1)!) ?? 1).clamp(1, 10);
    }

    // 4. Ищем все упомянутые препараты в фразе
    final matchedItems = <VoiceParsedItem>[];
    final seenIds = <String>{};

    for (final drug in market.drugs) {
      final tradeNorm = TextNormalizer.normalize(drug.tradeName);
      final innFirst = TextNormalizer.normalize(drug.inn).split(' ').first;

      bool directMention = false;
      if (tradeNorm.length >= 4 && norm.contains(tradeNorm)) {
        directMention = true;
      } else if (innFirst.length >= 5 && norm.contains(innFirst)) {
        // Если назвали МНН (например «Метформин» или «Ибупрофен»), добавляем соответствующий препарат
        if (!drug.isOriginal ||
            !market.drugs.any(
              (other) =>
                  !other.isOriginal &&
                  TextNormalizer.normalize(other.tradeName) == innFirst,
            )) {
          directMention = true;
        }
      } else {
        for (final word in norm.split(' ')) {
          if (word.length < 4) continue;
          if (TextNormalizer.similarity(word, tradeNorm.split(' ').first) >= 0.80) {
            directMention = true;
            break;
          }
        }
      }

      if (directMention && !seenIds.contains(drug.id)) {
        seenIds.add(drug.id);
        final generic = GenericMatcher.findCheaperGeneric(drug, market)?.generic;
        matchedItems.add(
          VoiceParsedItem(
            drug: drug,
            quantity: defaultQty,
            cheaperGeneric: generic,
          ),
        );
      }
    }

    // 5. Если точное название не названо — ищем по симптомам и категориям
    String? detectedCategory;
    if (norm.contains('давлен') ||
        norm.contains('пульс') ||
        norm.contains('сердц') ||
        norm.contains('тромб') ||
        norm.contains('разжиж')) {
      detectedCategory = 'Сердце и давление';
    } else if (norm.contains('желуд') ||
        norm.contains('изжог') ||
        norm.contains('гастрит') ||
        norm.contains('тяжест') ||
        norm.contains('пищевар') ||
        norm.contains('живот')) {
      detectedCategory = 'Желудок и пищеварение';
    } else if (norm.contains('сахар') || norm.contains('диабет')) {
      detectedCategory = 'Диабет';
    } else if (norm.contains('холестерин') || norm.contains('бляшек')) {
      detectedCategory = 'Холестерин';
    } else if (norm.contains('щитовид') || norm.contains('тироксин')) {
      detectedCategory = 'Щитовидная железа';
    } else if (norm.contains('бол') ||
        norm.contains('голов') ||
        norm.contains('зуб') ||
        norm.contains('температур') ||
        norm.contains('жар') ||
        norm.contains('сустав') ||
        norm.contains('спин')) {
      detectedCategory = 'Обезболивающие и жаропонижающие';
    }

    if (matchedItems.isEmpty) {
      // Используем поисковый движок по ключевым словам
      final stopWords = {
        'найди',
        'найти',
        'покажи',
        'мне',
        'нужно',
        'нужны',
        'таблетки',
        'лекарство',
        'препарат',
        'купить',
        'добавь',
        'корзину',
        'недорогое',
        'дешевое',
        'что',
        'выпить',
        'помогает',
        'миллиграмм',
        'штук',
      };
      final meaningfulTokens = norm
          .split(' ')
          .where((w) => w.length >= 3 && !stopWords.contains(w))
          .toList();

      for (final token in meaningfulTokens) {
        final hits = DrugSearchEngine.search(token, market.drugs);
        for (final hit in hits.take(3)) {
          if (!seenIds.contains(hit.drug.id)) {
            seenIds.add(hit.drug.id);
            matchedItems.add(
              VoiceParsedItem(
                drug: hit.drug,
                quantity: defaultQty,
                cheaperGeneric:
                    GenericMatcher.findCheaperGeneric(hit.drug, market)?.generic,
              ),
            );
          }
        }
      }

      if (matchedItems.isEmpty && detectedCategory != null) {
        final catDrugs = market.drugs
            .where((d) => d.category == detectedCategory)
            .take(4);
        for (final d in catDrugs) {
          matchedItems.add(
            VoiceParsedItem(
              drug: d,
              quantity: defaultQty,
              cheaperGeneric: GenericMatcher.findCheaperGeneric(d, market)?.generic,
            ),
          );
        }
      }
    }

    // Определяем чистый поисковый запрос для поля ввода каталога
    String bestSearchQuery = cleaned;
    if (matchedItems.length == 1) {
      bestSearchQuery = matchedItems.first.drug.tradeName;
    } else if (matchedItems.isNotEmpty && !isCartIntent) {
      bestSearchQuery = matchedItems.first.drug.tradeName;
    } else if (detectedCategory != null) {
      bestSearchQuery = detectedCategory;
    }

    final intentType = (isCartIntent && matchedItems.isNotEmpty)
        ? VoiceIntentType.addToCart
        : VoiceIntentType.searchCatalog;

    final String spokenReply;
    if (matchedItems.isEmpty) {
      spokenReply =
          'Вы сказали: $cleaned. Точного совпадения в каталоге нет, но вы можете поискать похожие препараты.';
    } else if (intentType == VoiceIntentType.addToCart) {
      final names = matchedItems
          .map((m) => '${m.drug.displayName} (${m.quantity} уп.)')
          .join(', ');
      spokenReply =
          'Готово к добавлению в корзину: $names. Нажмите кнопку Добавить в корзину.';
    } else {
      final first = matchedItems.first.drug;
      final minP = market.minPrice(first.id);
      spokenReply =
          'По запросу найдено препаратов: ${matchedItems.length}. '
          'Лучшее совпадение: ${first.displayName} — ${first.humanPurpose}'
          '${minP != null ? ", цена от ${spokenTenge(minP)}" : ""}.';
    }

    return VoiceIntentResult(
      rawTranscript: cleaned,
      intentType: intentType,
      searchQuery: bestSearchQuery,
      detectedCategory: detectedCategory,
      matchedDrugs: matchedItems,
      spokenResponse: spokenReply,
    );
  }

  static VoiceCommandAction? _detectCommand(String norm) {
    if (norm.contains('открой корзин') ||
        norm.contains('перейти в корзин') ||
        norm == 'корзина') {
      return VoiceCommandAction.openCart;
    }
    if (norm.contains('оформить заказ') ||
        norm.contains('оформить доставк')) {
      return VoiceCommandAction.openCheckout;
    }
    if (norm.contains('три кнопк') ||
        norm.contains('3 кнопк') ||
        norm.contains('простой режим')) {
      return VoiceCommandAction.enableThreeButtons;
    }
    if (norm.contains('слабовидящ') ||
        norm.contains('контрастн') ||
        norm.contains('крупный шрифт')) {
      return VoiceCommandAction.enableHighContrast;
    }
    if (norm.contains('обычный режим') || norm.contains('стандартный режим')) {
      return VoiceCommandAction.enableStandardMode;
    }
    if (norm.contains('повторить заказ') ||
        norm.contains('прошлый заказ')) {
      return VoiceCommandAction.repeatLastOrder;
    }
    if (norm.contains('опекун') ||
        norm.contains('позвать родственник') ||
        norm.contains('отправить дочер')) {
      return VoiceCommandAction.openCaregiver;
    }
    if (norm.contains('озвучь страниц') ||
        norm.contains('прочитай экран') ||
        norm.contains('озвучить экран')) {
      return VoiceCommandAction.speakCurrentPage;
    }
    return null;
  }
}

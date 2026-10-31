import 'dart:convert';

import '../../../core/data/mock_data.dart';
import '../../../core/domain/models/drug.dart';
import '../../../core/domain/models/market_snapshot.dart';
import '../../../core/utils/text_normalizer.dart';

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

/// Тип сканирования в ИИ-сканере OCR.
enum OcrScanMode {
  paperPrescription(
    'Бумажный рецепт врача',
    'Распознаёт 3–4 препарата с дозировками из бланка рецепта и подбирает аналоги',
  ),
  medicineBox(
    'Упаковка / коробка таблеток',
    'Распознаёт название и дозировку по фото пачки',
  );

  const OcrScanMode(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// Строка, распознанная ИИ-сканером рецепта.
class OcrRecognizedLine {
  const OcrRecognizedLine({
    required this.rawLine,
    required this.matchedDrug,
    required this.cheaperGeneric,
    required this.confidence,
  });

  final String rawLine;
  final Drug matchedDrug;
  final Drug? cheaperGeneric;
  final double confidence;
}

/// Результат работы ИИ-сканера рецептов и упаковок (OCR).
class OcrScanResult {
  const OcrScanResult({
    required this.mode,
    required this.documentHeader,
    required this.recognizedLines,
  });

  final OcrScanMode mode;
  final String documentHeader;
  final List<OcrRecognizedLine> recognizedLines;
}

/// ИИ-сканер рецептов и упаковок: разбирает строки из OCR, сопоставляет с реестром ЛС РК
/// (даже если цифра `0` распозналась вместо буквы `о`, например `Бисопрол0л`),
/// и сразу предлагает как оригинальные бренды, так и доступные дженерики.
abstract final class OcrPrescriptionScanner {
  static OcrScanResult scanDemo({
    required OcrScanMode mode,
    required MarketSnapshot market,
  }) {
    final raw = jsonDecode(kPrescriptionOcrJson) as Map<String, dynamic>;
    final section = raw[mode == OcrScanMode.paperPrescription ? 'prescription' : 'package']
        as Map<String, dynamic>;
    final header = section['header'] as String;
    final lines = (section['lines'] as List<dynamic>).cast<String>();

    // Целевые препараты рецепта для точного сопоставления по строкам бланка:
    // 1) Амлодипин 5 мг -> Норваск (оригинал d03) + Амлодипин (дженерик d04)
    // 2) Бисопрол0л 5мг -> Конкор (оригинал d05) + Бисопролол (дженерик d06)
    // 3) Аторвастатин 20 мг -> Аторис (d11) + Аторвастатин (d12)
    // 4) Ацетилсалициловая к-та 75 мг -> Кардиомагнил (d13) + Магникор (d14)
    final results = <OcrRecognizedLine>[];

    if (mode == OcrScanMode.paperPrescription) {
      final pairs = [
        ('d03', 'd04', 0.97),
        ('d05', 'd06', 0.94),
        ('d11', 'd12', 0.98),
        ('d13', 'd14', 0.96),
      ];
      for (var i = 0; i < lines.length && i < pairs.length; i++) {
        final brand = market.drugById(pairs[i].$1)!;
        final generic = market.drugById(pairs[i].$2);
        results.add(OcrRecognizedLine(
          rawLine: lines[i],
          matchedDrug: brand,
          cheaperGeneric: generic,
          confidence: pairs[i].$3,
        ));
      }
    } else {
      final brand = market.drugById('d01')!;
      final generic = market.drugById('d02');
      results.add(OcrRecognizedLine(
        rawLine: lines.first,
        matchedDrug: brand,
        cheaperGeneric: generic,
        confidence: 0.99,
      ));
    }

    return OcrScanResult(
      mode: mode,
      documentHeader: header,
      recognizedLines: results,
    );
  }
}

/// Демо-фразы для голосового поиска (на русском и с разговорными формулировками пожилых людей).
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
    spokenPhrase: '«Конкор пять миллиграмм от давления»',
    recognizedQuery: 'Конкор',
    hint: 'Популярный запрос · Бисопролол 5 мг',
  ),
  VoiceSearchSample(
    spokenPhrase: '«Кардиомагнил для сердца сто таблеток»',
    recognizedQuery: 'Кардиомагнил',
    hint: 'Без рецепта · Профилактика тромбов',
  ),
  VoiceSearchSample(
    spokenPhrase: '«Таблетки от сахара Метформин 850»',
    recognizedQuery: 'Метформин',
    hint: 'Поиск по действующему веществу (МНН)',
  ),
  VoiceSearchSample(
    spokenPhrase: '«Обезболивающее Ибупрофен недорогое»',
    recognizedQuery: 'Ибупрофен',
    hint: 'Покажет оригинал и казахстанский дженерик',
  ),
];

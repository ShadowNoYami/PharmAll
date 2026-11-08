import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/smart_cart/domain/generic_matcher.dart';
import '../domain/models/drug.dart';
import '../providers/app_providers.dart';
import '../services/tts_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

/// Понятная и наглядная карточка лекарственного препарата (WCAG 2.1 Level AAA).
///
/// * Сразу показывает простыми словами, **для чего нужно лекарство** и **когда его принимать**.
/// * Кнопка «🔊» озвучивает голосом назначение, способ приёма и цену препарата.
/// * Кнопка «О лекарстве» открывает подробную инструкцию (что делает, от чего помогает,
///   в какое время суток пить) и цены в аптеках.
/// * Если препарат уже в корзине, вместо запутанной кнопки «+1» появляются удобные кнопки `−` и `+`.
class AccessibleDrugCard extends ConsumerWidget {
  const AccessibleDrugCard({
    super.key,
    required this.drug,
    required this.onTapDetails,
    this.matchedByInn = false,
    this.matchedByTypo = false,
  });

  final Drug drug;
  final VoidCallback onTapDetails;
  final bool matchedByInn;
  final bool matchedByTypo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final settings = ref.watch(accessibilityProvider);
    final cart = ref.watch(cartProvider);
    final tts = ref.watch(ttsProvider);
    final minPrice = market.minPrice(drug.id);
    final pharmaciesCount = market.pharmaciesWithStock(drug.id);
    final genericMatch = GenericMatcher.findCheaperGeneric(drug, market);
    final inCartItem = cart.items.where((i) => i.drug.id == drug.id).firstOrNull;
    final isHc = settings.isHighContrast;
    final minBtnHeight = settings.minTouchTargetSize;
    final scheme = Theme.of(context).colorScheme;
    final catColor = isHc ? scheme.onSurface : AppTheme.categoryColor(drug.category);
    final catIcon = AppTheme.categoryIcon(drug.category);

    final voiceTitle = 'О лекарстве: ${drug.displayName}';
    final isSpeakingThisCard = tts.isActive && tts.currentTitle == voiceTitle;
    final semanticSummary = drug.semanticLabel(minPrice: minPrice);

    return Card(
      child: Padding(
        padding: EdgeInsets.all(settings.tremorFilterEnabled ? 20 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Основная кликабельная область карточки -> открывает страницу описания лекарства
            Semantics(
              button: true,
              label: '$semanticSummary. В наличии в $pharmaciesCount аптеках. '
                  'Двойное нажатие — открыть понятное описание: что делает, для чего и когда принимать.',
              excludeSemantics: true,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: onTapDetails,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Верхний ряд понятных плашек: Категория + Рецепт
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _CategoryBadge(
                          icon: catIcon,
                          label: AppTheme.shortCategoryLabel(drug.category),
                          color: catColor,
                          highContrast: isHc,
                        ),
                        _StatusBadge(
                          text: drug.isRx ? 'По рецепту врача' : 'Без рецепта',
                          isWarning: drug.isRx,
                          highContrast: isHc,
                        ),
                        if (matchedByInn)
                          _StatusBadge(
                            text: 'По веществу: ${drug.inn}',
                            isWarning: false,
                            highContrast: isHc,
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 2. Крупное название и цена (адаптивно переносятся при крупном шрифте / узком экране)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                        final stackPrice =
                            constraints.maxWidth < 310 || textScale > 1.35;
                        final titleBlock = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              drug.displayName,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${drug.inn} · ${drug.packSize} шт. (${drug.country})',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: isHc
                                    ? scheme.onSurface
                                    : scheme.onSurface.withValues(alpha: 0.72),
                              ),
                            ),
                          ],
                        );
                        final priceBlock = minPrice != null
                            ? Column(
                                crossAxisAlignment: stackPrice
                                    ? CrossAxisAlignment.start
                                    : CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    'от ${formatTenge(minPrice)}',
                                    style: TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.w900,
                                      color: isHc
                                          ? scheme.onSurface
                                          : AppTheme.brandPrimary,
                                    ),
                                  ),
                                  Text(
                                    'в $pharmaciesCount аптеках',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: isHc
                                          ? scheme.onSurface
                                          : scheme.onSurface.withValues(alpha: 0.7),
                                    ),
                                  ),
                                ],
                              )
                            : const Text(
                                'Нет в наличии',
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                ),
                              );
                        if (stackPrice) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              titleBlock,
                              const SizedBox(height: 8),
                              priceBlock,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: titleBlock),
                            const SizedBox(width: 12),
                            priceBlock,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),

                    // 3. Понятное человеку описание: ДЛЯ ЧЕГО И КОГДА ПРИНИМАТЬ прямо на карточке
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isHc ? scheme.surface : const Color(0xFFF4F8F7),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isHc ? scheme.onSurface : const Color(0xFFD6E5E1),
                          width: isHc ? 2 : 1,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.help_outline_rounded,
                                size: 20,
                                color: isHc ? scheme.onSurface : AppTheme.brandPrimary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Для чего: ${drug.humanPurpose}',
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.schedule_rounded,
                                size: 20,
                                color: isHc ? scheme.onSurface : AppTheme.brandSecondary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Когда пить: ${drug.usage}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    height: 1.3,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 4. Ненавязчивый и понятный блок более дешёвого аналога
            if (genericMatch != null) ...[
              const SizedBox(height: 12),
              _GenericSuggestionBanner(
                match: genericMatch,
                highContrast: isHc,
                onChooseGeneric: () {
                  ref.read(cartProvider.notifier).addDrug(genericMatch.generic);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                        'Добавлен аналог «${genericMatch.generic.displayName}» '
                        '(дешевле на ${formatTenge(genericMatch.unitSaving)})',
                      ),
                    ),
                  );
                },
              ),
            ],

            const SizedBox(height: 14),

            // 5. Крупные и понятные кнопки действий (Озвучить + О лекарстве + В корзину)
            LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                final stackActions = constraints.maxWidth < 440 ||
                    textScale > 1.2 ||
                    inCartItem != null;

                final speakBtn = Semantics(
                  button: true,
                  label: isSpeakingThisCard
                      ? 'Остановить озвучку ${drug.displayName}'
                      : 'Озвучить карточку ${drug.displayName}',
                  excludeSemantics: true,
                  child: IconButton.outlined(
                    tooltip: isSpeakingThisCard ? 'Остановить озвучку' : 'Озвучить',
                    style: IconButton.styleFrom(
                      minimumSize: Size(minBtnHeight, minBtnHeight),
                      backgroundColor: isSpeakingThisCard
                          ? (isHc ? scheme.onSurface : AppTheme.brandPrimary)
                          : null,
                      foregroundColor: isSpeakingThisCard
                          ? (isHc ? scheme.surface : Colors.white)
                          : (isHc ? scheme.onSurface : AppTheme.brandPrimary),
                    ),
                    onPressed: () {
                      final text = PageVoiceoverBuilder.buildFullDrugGuideText(
                        drug,
                        market: market,
                      );
                      ref.read(ttsProvider.notifier).toggleSpeak(
                            text,
                            title: voiceTitle,
                          );
                    },
                    icon: Icon(
                      isSpeakingThisCard
                          ? Icons.stop_circle_rounded
                          : Icons.volume_up_rounded,
                      size: 22,
                    ),
                  ),
                );

                final detailsBtn = Semantics(
                  button: true,
                  label:
                      'Подробно о лекарстве ${drug.displayName}: что делает, для чего, когда принимать и цены',
                  excludeSemantics: true,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: Size(minBtnHeight, minBtnHeight),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    ),
                    onPressed: onTapDetails,
                    icon: const Icon(Icons.menu_book_rounded, size: 20),
                    label: const Text('О лекарстве'),
                  ),
                );

                final cartAction = inCartItem == null
                    ? Semantics(
                        button: true,
                        label:
                            'Взять ${drug.displayName} в корзину за ${minPrice != null ? spokenTenge(minPrice) : ""}',
                        excludeSemantics: true,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: Size.fromHeight(minBtnHeight),
                          ),
                          onPressed: minPrice == null
                              ? null
                              : () => ref.read(cartProvider.notifier).addDrug(drug),
                          icon: const Icon(Icons.add_shopping_cart_rounded),
                          label: const Text('В корзину'),
                        ),
                      )
                    : _InCartQuantityControls(
                        drug: drug,
                        quantity: inCartItem.quantity,
                        minHeight: minBtnHeight,
                        highContrast: isHc,
                      );

                if (stackActions) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          speakBtn,
                          const SizedBox(width: 8),
                          Expanded(child: detailsBtn),
                        ],
                      ),
                      SizedBox(height: settings.tremorFilterEnabled ? 12 : 8),
                      cartAction,
                    ],
                  );
                }

                return Row(
                  children: [
                    speakBtn,
                    const SizedBox(width: 8),
                    detailsBtn,
                    SizedBox(width: settings.tremorFilterEnabled ? 12 : 8),
                    Expanded(child: cartAction),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _InCartQuantityControls extends ConsumerWidget {
  const _InCartQuantityControls({
    required this.drug,
    required this.quantity,
    required this.minHeight,
    required this.highContrast,
  });

  final Drug drug;
  final int quantity;
  final double minHeight;
  final bool highContrast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: BoxConstraints(minHeight: minHeight),
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
      decoration: BoxDecoration(
        color: highContrast ? scheme.surface : AppTheme.brandPrimarySoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: highContrast ? scheme.onSurface : AppTheme.brandPrimary,
          width: highContrast ? 3 : 2,
        ),
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Убрать одну упаковку ${drug.displayName}',
            excludeSemantics: true,
            child: IconButton(
              onPressed: () =>
                  ref.read(cartProvider.notifier).setQuantity(drug.id, quantity - 1),
              icon: const Icon(Icons.remove_rounded),
            ),
          ),
          Expanded(
            child: Text(
              'В корзине: $quantity шт.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: highContrast ? scheme.onSurface : AppTheme.brandPrimary,
              ),
            ),
          ),
          Semantics(
            button: true,
            label: 'Добавить ещё одну упаковку ${drug.displayName}',
            excludeSemantics: true,
            child: IconButton(
              onPressed: () =>
                  ref.read(cartProvider.notifier).setQuantity(drug.id, quantity + 1),
              icon: const Icon(Icons.add_rounded),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({
    required this.icon,
    required this.label,
    required this.color,
    required this.highContrast,
  });

  final IconData icon;
  final String label;
  final Color color;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = highContrast ? scheme.surface : color.withValues(alpha: 0.10);
    final fg = highContrast ? scheme.onSurface : color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highContrast ? scheme.onSurface : color.withValues(alpha: 0.35),
          width: highContrast ? 2 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: fg),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.text,
    required this.isWarning,
    required this.highContrast,
  });

  final String text;
  final bool isWarning;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = highContrast
        ? scheme.surface
        : (isWarning ? AppTheme.rxBadgeSoft : AppTheme.savingsGreenSoft);
    final fg = highContrast
        ? scheme.onSurface
        : (isWarning ? AppTheme.rxBadgeColor : AppTheme.savingsGreen);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: highContrast ? scheme.onSurface : fg.withValues(alpha: 0.35),
          width: highContrast ? 2 : 1,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: fg,
        ),
      ),
    );
  }
}

/// Компактный и понятный баннер более дешёвого аналога с тем же действующим веществом.
class _GenericSuggestionBanner extends StatelessWidget {
  const _GenericSuggestionBanner({
    required this.match,
    required this.highContrast,
    required this.onChooseGeneric,
  });

  final GenericMatch match;
  final bool highContrast;
  final VoidCallback onChooseGeneric;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Semantics(
      container: true,
      label: 'Есть более дешёвый аналог с тем же составом: '
          '${match.generic.displayName}, цена от ${spokenTenge(match.genericMinPrice)}. '
          'Выгода ${spokenTenge(match.unitSaving)}.',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: highContrast ? scheme.surface : AppTheme.savingsGreenSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highContrast ? scheme.onSurface : AppTheme.savingsGreen,
            width: highContrast ? 2.5 : 1.5,
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(1.0);
            final stackGeneric = constraints.maxWidth < 310 || textScale > 1.3;
            final infoRow = Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.savings_rounded,
                  size: 24,
                  color: highContrast ? scheme.onSurface : AppTheme.savingsGreen,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Аналог с тем же составом: ${match.generic.displayName}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                          color: highContrast
                              ? scheme.onSurface
                              : AppTheme.savingsGreen,
                        ),
                      ),
                      Text(
                        'от ${formatTenge(match.genericMinPrice)} · дешевле на ${formatTenge(match.unitSaving)}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
            final actionBtn = FilledButton.tonal(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
              onPressed: onChooseGeneric,
              child: const Text(
                'Взять аналог',
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
              ),
            );
            if (stackGeneric) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  infoRow,
                  const SizedBox(height: 8),
                  actionBtn,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: infoRow),
                const SizedBox(width: 8),
                actionBtn,
              ],
            );
          },
        ),
      ),
    );
  }
}

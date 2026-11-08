import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/models/drug.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/accessibility_app_bar.dart';
import '../../smart_cart/domain/generic_matcher.dart';

/// Страница лекарства с понятным человеческим описанием сразу на первом экране:
/// 1. **Коротко — зачем нужны эти таблетки** + кнопка полной озвучки голосом.
/// 2. **Для чего применяется** (от каких симптомов и болезней помогает) + озвучка раздела.
/// 3. **Что делает лекарство** (как работает в организме простыми словами) + озвучка раздела.
/// 4. **Когда и как принимать** (наглядная шкала Утро / День / Вечер, связь с едой, дозировка) + озвучка раздела.
/// 5. **Важно помнить** (предупреждения и ограничения без сложного медицинского жаргона) + озвучка раздела.
/// 6. **Выгодный аналог** и **цены в аптеках рядом** + закреплённая кнопка покупки внизу экрана.
class DrugDetailScreen extends ConsumerWidget {
  const DrugDetailScreen({super.key, required this.drugId});

  final String drugId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final market = ref.watch(marketProvider);
    final settings = ref.watch(accessibilityProvider);
    final cart = ref.watch(cartProvider);
    final tts = ref.watch(ttsProvider);
    final drug = market.drugById(drugId);

    if (drug == null) {
      return Scaffold(
        appBar: const AccessibilityAppBar(title: 'Лекарство'),
        body: Center(
          child: FilledButton(
            onPressed: () => context.go('/'),
            child: const Text('Вернуться к списку лекарств'),
          ),
        ),
      );
    }

    final offers = market.offersFor(drug.id, inStockOnly: false);
    final minPrice = market.minPrice(drug.id);
    final genericMatch = GenericMatcher.findCheaperGeneric(drug, market);
    final allSameInn = GenericMatcher.findAllByInn(drug, market);
    final inCartItem = cart.items.where((i) => i.drug.id == drug.id).firstOrNull;
    final isHc = settings.isHighContrast;
    final scheme = Theme.of(context).colorScheme;
    final catColor = isHc ? scheme.onSurface : AppTheme.categoryColor(drug.category);
    final catIcon = AppTheme.categoryIcon(drug.category);

    final fullGuideTitle = 'Инструкция: ${drug.displayName}';
    final fullGuideScript = PageVoiceoverBuilder.buildFullDrugGuideText(
      drug,
      market: market,
    );
    final isSpeakingFull = tts.isActive && tts.currentTitle == fullGuideTitle;

    return Scaffold(
      appBar: AccessibilityAppBar(
        title: drug.displayName,
        customVoiceoverTitle: fullGuideTitle,
        customVoiceoverText: fullGuideScript,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          // ===================================================================
          // 1. КОМПАКТНАЯ ШАПКА ЛЕКАРСТВА (Название, главное назначение и озвучка)
          // ===================================================================
          Semantics(
            container: true,
            label: drug.semanticLabel(minPrice: minPrice),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _DetailPill(
                          icon: catIcon,
                          text: AppTheme.shortCategoryLabel(drug.category),
                          color: catColor,
                          highContrast: isHc,
                        ),
                        _DetailPill(
                          icon: drug.isRx
                              ? Icons.medical_information_rounded
                              : Icons.check_circle_outline_rounded,
                          text: drug.isRx ? 'По рецепту врача' : 'Без рецепта',
                          color: drug.isRx ? AppTheme.rxBadgeColor : AppTheme.savingsGreen,
                          highContrast: isHc,
                        ),
                        _DetailPill(
                          icon: Icons.verified_outlined,
                          text: drug.isOriginal
                              ? 'Оригинал (${drug.country})'
                              : 'Доступный аналог (${drug.country})',
                          color: AppTheme.brandSecondary,
                          highContrast: isHc,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                        final stackSpeakBtn =
                            constraints.maxWidth < 330 || textScale > 1.3;
                        final titleCol = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              drug.displayName,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                                height: 1.15,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Действующее вещество: ${drug.inn} · ${drug.packSize} шт.',
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        );
                        final speakBtn = FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(48, 48),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            backgroundColor: isSpeakingFull
                                ? (isHc ? scheme.onSurface : AppTheme.brandPrimary)
                                : null,
                            foregroundColor: isSpeakingFull
                                ? (isHc ? scheme.surface : Colors.white)
                                : null,
                          ),
                          onPressed: () {
                            ref.read(ttsProvider.notifier).toggleSpeak(
                                  fullGuideScript,
                                  title: fullGuideTitle,
                                );
                          },
                          icon: Icon(
                            isSpeakingFull
                                ? Icons.stop_circle_rounded
                                : Icons.volume_up_rounded,
                            size: 22,
                          ),
                          label: Text(isSpeakingFull ? 'Стоп' : 'Озвучить'),
                        );
                        if (stackSpeakBtn) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              titleCol,
                              const SizedBox(height: 10),
                              speakBtn,
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(child: titleCol),
                            const SizedBox(width: 8),
                            speakBtn,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isHc ? scheme.surface : AppTheme.brandPrimarySoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isHc ? scheme.onSurface : AppTheme.brandPrimary,
                          width: isHc ? 2.5 : 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.lightbulb_rounded,
                            size: 24,
                            color: isHc ? scheme.onSurface : AppTheme.brandPrimary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              drug.humanPurpose,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                                height: 1.25,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ===================================================================
          // 2. ДЛЯ ЧЕГО ПРИМЕНЯЕТСЯ (От чего помогает / При каких симптомах)
          // ===================================================================
          const SizedBox(height: 12),
          _GuideSectionCard(
            icon: Icons.assignment_turned_in_rounded,
            accentColor: AppTheme.brandPrimary,
            highContrast: isHc,
            title: 'Для чего применяется (от чего помогает)',
            subtitle: 'Симптомы и состояния, при которых назначают это лекарство:',
            onSpeak: () => ref.read(ttsProvider.notifier).toggleSpeak(
                  'Для чего применяется ${drug.displayName}: '
                  '${drug.indications.isNotEmpty ? drug.indications.join(". ") : drug.humanPurpose}',
                  title: '${drug.displayName} · Для чего применяется',
                ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (drug.indications.isNotEmpty)
                  for (final indication in drug.indications)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 22,
                            color: isHc ? scheme.onSurface : AppTheme.savingsGreen,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              indication,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                else
                  Text(
                    drug.humanPurpose,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                  ),
              ],
            ),
          ),

          // ===================================================================
          // 3. ЧТО ДЕЛАЕТ ЛЕКАРСТВО (Как оно работает в организме простыми словами)
          // ===================================================================
          const SizedBox(height: 12),
          _GuideSectionCard(
            icon: Icons.medical_services_rounded,
            accentColor: AppTheme.brandSecondary,
            highContrast: isHc,
            title: 'Что делает лекарство (как работает)',
            subtitle: 'Объяснение действия препарата простыми словами:',
            onSpeak: () => ref.read(ttsProvider.notifier).toggleSpeak(
                  'Что делает ${drug.displayName}: ${drug.humanWhatItDoes}',
                  title: '${drug.displayName} · Что делает',
                ),
            child: Text(
              drug.humanWhatItDoes,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                height: 1.45,
              ),
            ),
          ),

          // ===================================================================
          // 4. КОГДА И КАК ПРИНИМАТЬ (Наглядная шпаргалка времени суток и еды)
          // ===================================================================
          const SizedBox(height: 12),
          _GuideSectionCard(
            icon: Icons.schedule_rounded,
            accentColor: const Color(0xFF0D9488),
            highContrast: isHc,
            title: 'Когда и как правильно принимать',
            subtitle: 'Время суток, связь с едой и правила приёма:',
            onSpeak: () => ref.read(ttsProvider.notifier).toggleSpeak(
                  'Когда и как принимать ${drug.displayName}. '
                  'Связь с едой: ${drug.mealRelation}. '
                  'Когда пить: ${drug.humanWhenToTake}. '
                  'Как принимать: ${drug.humanHowToTake}',
                  title: '${drug.displayName} · Когда и как принимать',
                ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _TimeOfDayVisualizer(
                  activeSlots: drug.timeOfDay,
                  highContrast: isHc,
                ),
                const SizedBox(height: 12),
                if (drug.mealRelation.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isHc ? scheme.surface : AppTheme.brandSecondarySoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isHc
                            ? scheme.onSurface
                            : AppTheme.brandSecondary.withValues(alpha: 0.4),
                        width: isHc ? 2 : 1.2,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.restaurant_rounded,
                          size: 24,
                          color: isHc ? scheme.onSurface : AppTheme.brandSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'До или после еды:',
                                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                drug.mealRelation,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                _KeyValueInstructionRow(
                  icon: Icons.access_time_filled_rounded,
                  label: 'Когда пить:',
                  value: drug.humanWhenToTake,
                  highContrast: isHc,
                ),
                const SizedBox(height: 8),
                _KeyValueInstructionRow(
                  icon: Icons.local_drink_rounded,
                  label: 'Как принимать:',
                  value: drug.humanHowToTake,
                  highContrast: isHc,
                ),
              ],
            ),
          ),

          // ===================================================================
          // 5. ВАЖНО ПОМНИТЬ (Предупреждения и когда нельзя)
          // ===================================================================
          if (drug.warnings.isNotEmpty) ...[
            const SizedBox(height: 12),
            _GuideSectionCard(
              icon: Icons.warning_amber_rounded,
              accentColor: AppTheme.warningAmber,
              highContrast: isHc,
              title: 'Важно помнить (меры предосторожности)',
              subtitle: 'Обратите внимание перед началом приёма:',
              onSpeak: () => ref.read(ttsProvider.notifier).toggleSpeak(
                    'Важно помнить при приёме ${drug.displayName}: ${drug.warnings.join(". ")}',
                    title: '${drug.displayName} · Важно помнить',
                  ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final warning in drug.warnings)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            Icons.info_rounded,
                            size: 22,
                            color: isHc ? scheme.onSurface : AppTheme.warningAmber,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              warning,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                height: 1.35,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],

          // ===================================================================
          // 6. ВЫГОДНЫЙ АНАЛОГ С ТЕМ ЖЕ ДЕЙСТВУЮЩИМ ВЕЩЕСТВОМ
          // ===================================================================
          if (genericMatch != null) ...[
            const SizedBox(height: 14),
            _GenericComparisonCard(
              match: genericMatch,
              highContrast: isHc,
              onReplaceAndAdd: () {
                ref.read(cartProvider.notifier).addDrug(genericMatch.generic);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Добавлен сертифицированный аналог ${genericMatch.generic.displayName} '
                      '(экономия ${formatTenge(genericMatch.unitSaving)})',
                    ),
                  ),
                );
                context.go('/cart');
              },
            ),
          ],

          // Другие препараты с тем же действующим веществом
          if (allSameInn.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              'Препараты с тем же действующим веществом (${drug.inn}):',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            for (final sibling in allSameInn)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final textScale =
                            MediaQuery.textScalerOf(context).scale(1.0);
                        final stackSibling =
                            constraints.maxWidth < 340 || textScale > 1.3;
                        final infoCol = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${sibling.displayName} (${sibling.country})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${sibling.manufacturer} · от ${formatTenge(market.minPrice(sibling.id) ?? 0)}',
                              style: const TextStyle(fontWeight: FontWeight.w700),
                            ),
                          ],
                        );
                        final viewBtn = OutlinedButton(
                          onPressed: () => context.go('/drug/${sibling.id}'),
                          child: const Text('Посмотреть'),
                        );
                        if (stackSibling) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              infoCol,
                              const SizedBox(height: 8),
                              viewBtn,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: infoCol),
                            const SizedBox(width: 8),
                            viewBtn,
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
          ],

          // ===================================================================
          // 7. ЦЕНЫ И НАЛИЧИЕ В АПТЕКАХ ГОРОДА
          // ===================================================================
          const SizedBox(height: 18),
          const Text(
            'Где купить — цены в аптеках города:',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          for (final offer in offers) ...[
            Builder(
              builder: (context) {
                final pharmacy = market.pharmacyById(offer.pharmacyId);
                if (pharmacy == null) return const SizedBox.shrink();
                final distKm = market.distanceKm(pharmacy);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Semantics(
                    container: true,
                    label: 'Аптека ${pharmacy.name}, адрес ${pharmacy.address}, '
                        'расстояние ${spokenDistance(distKm)}. '
                        '${offer.inStock ? "Цена ${spokenTenge(offer.price)}, в наличии ${offer.stock} упаковок" : "Нет в наличии"}.',
                    excludeSemantics: true,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: LayoutBuilder(
                          builder: (context, constraints) {
                            final textScale =
                                MediaQuery.textScalerOf(context).scale(1.0);
                            final stackOffer =
                                constraints.maxWidth < 310 || textScale > 1.35;
                            final pharmacyCol = Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${pharmacy.name} · ${pharmacy.address}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '📍 ${formatDistance(distKm)} от вас · 🕒 ${pharmacy.workingHours}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            );
                            final priceCol = Column(
                              crossAxisAlignment: stackOffer
                                  ? CrossAxisAlignment.start
                                  : CrossAxisAlignment.end,
                              children: [
                                Text(
                                  formatTenge(offer.price),
                                  style: TextStyle(
                                    fontSize: 19,
                                    fontWeight: FontWeight.w900,
                                    color: isHc
                                        ? scheme.onSurface
                                        : AppTheme.brandPrimary,
                                  ),
                                ),
                                Text(
                                  offer.inStock
                                      ? 'В наличии (${offer.stock} уп.)'
                                      : 'Нет в наличии',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: isHc
                                        ? scheme.onSurface
                                        : (offer.inStock
                                            ? AppTheme.savingsGreen
                                            : AppTheme.rxBadgeColor),
                                  ),
                                ),
                              ],
                            );
                            if (stackOffer) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  pharmacyCol,
                                  const SizedBox(height: 8),
                                  priceCol,
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(child: pharmacyCol),
                                const SizedBox(width: 12),
                                priceCol,
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],

          // Официальная регистрация внизу
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(
                'Сертификат РК: ${drug.registrationNumber} · '
                'Срок годности: до ${formatExpiry(drug.expiryDate)} · '
                '${drug.manufacturer} (${drug.country})',
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),

      // Закреплённая нижняя панель с ценой и крупной кнопкой добавления в корзину
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(
              top: BorderSide(
                color: isHc ? scheme.onSurface : Theme.of(context).dividerColor,
                width: isHc ? 3 : 1.5,
              ),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final textScale = MediaQuery.textScalerOf(context).scale(1.0);
              final stackBottomBar =
                  constraints.maxWidth < 360 || textScale > 1.25;
              final actionButton = inCartItem == null
                  ? FilledButton.icon(
                      onPressed: minPrice == null
                          ? null
                          : () {
                              ref.read(cartProvider.notifier).addDrug(drug);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '${drug.displayName} добавлен в корзину',
                                  ),
                                  action: SnackBarAction(
                                    label: 'В корзину',
                                    onPressed: () => context.go('/cart'),
                                  ),
                                ),
                              );
                            },
                      icon: const Icon(Icons.add_shopping_cart_rounded),
                      label: const Text(
                        'Взять в корзину',
                        textAlign: TextAlign.center,
                      ),
                    )
                  : FilledButton.icon(
                      onPressed: () => context.go('/cart'),
                      icon: const Icon(Icons.shopping_cart_checkout_rounded),
                      label: Text(
                        'В корзине (${inCartItem.quantity} шт.) → Оформить',
                        textAlign: TextAlign.center,
                      ),
                    );

              if (stackBottomBar) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 8,
                      runSpacing: 2,
                      children: [
                        const Text(
                          'Лучшая цена:',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          minPrice != null
                              ? 'от ${formatTenge(minPrice)}'
                              : 'Нет в наличии',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            color:
                                isHc ? scheme.onSurface : AppTheme.brandPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    actionButton,
                  ],
                );
              }

              return Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Лучшая цена:',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          minPrice != null
                              ? 'от ${formatTenge(minPrice)}'
                              : 'Нет в наличии',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color:
                                isHc ? scheme.onSurface : AppTheme.brandPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: actionButton,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DetailPill extends StatelessWidget {
  const _DetailPill({
    required this.icon,
    required this.text,
    required this.color,
    required this.highContrast,
  });

  final IconData icon;
  final String text;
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
              text,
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

class _GuideSectionCard extends StatelessWidget {
  const _GuideSectionCard({
    required this.icon,
    required this.accentColor,
    required this.highContrast,
    required this.title,
    required this.subtitle,
    required this.child,
    this.onSpeak,
  });

  final IconData icon;
  final Color accentColor;
  final bool highContrast;
  final String title;
  final String subtitle;
  final Widget child;
  final VoidCallback? onSpeak;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final headerColor = highContrast ? scheme.onSurface : accentColor;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: highContrast
                        ? scheme.surface
                        : accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: highContrast
                        ? Border.all(color: scheme.onSurface, width: 2)
                        : null,
                  ),
                  child: Icon(icon, color: headerColor, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: highContrast
                              ? scheme.onSurface
                              : scheme.onSurface.withValues(alpha: 0.72),
                        ),
                      ),
                    ],
                  ),
                ),
                if (onSpeak != null)
                  IconButton(
                    tooltip: 'Озвучить раздел «$title»',
                    onPressed: onSpeak,
                    icon: const Icon(Icons.volume_up_rounded, size: 22),
                  ),
              ],
            ),
            const Divider(height: 20),
            child,
          ],
        ),
      ),
    );
  }
}

/// Наглядная визуализация времени приёма (Утром / Днём / Вечером / При боли).
class _TimeOfDayVisualizer extends StatelessWidget {
  const _TimeOfDayVisualizer({
    required this.activeSlots,
    required this.highContrast,
  });

  final List<String> activeSlots;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    final isAsNeeded = activeSlots.contains('as_needed');
    final slots = [
      ('morning', 'Утром', Icons.wb_twilight_rounded),
      ('afternoon', 'Днём', Icons.wb_sunny_rounded),
      ('evening', 'Вечером', Icons.nights_stay_rounded),
    ];

    if (isAsNeeded) {
      final scheme = Theme.of(context).colorScheme;
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: highContrast ? scheme.surface : AppTheme.warningAmberSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: highContrast ? scheme.onSurface : AppTheme.warningAmber,
            width: highContrast ? 2.5 : 1.5,
          ),
        ),
        child: Row(
          children: [
            Icon(
              Icons.bolt_rounded,
              size: 28,
              color: highContrast ? scheme.onSurface : AppTheme.warningAmber,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Принимается по необходимости — только когда болит или поднялась температура (не нужно пить просто так по часам)',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900, height: 1.3),
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final textScale = MediaQuery.textScalerOf(context).scale(1.0);
        final useColumn = constraints.maxWidth < 310 || textScale > 1.35;
        if (useColumn) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < slots.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                _TimeSlotBox(
                  label: slots[i].$2,
                  icon: slots[i].$3,
                  active: activeSlots.contains(slots[i].$1),
                  highContrast: highContrast,
                ),
              ],
            ],
          );
        }
        return Row(
          children: [
            for (var i = 0; i < slots.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: _TimeSlotBox(
                  label: slots[i].$2,
                  icon: slots[i].$3,
                  active: activeSlots.contains(slots[i].$1),
                  highContrast: highContrast,
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _TimeSlotBox extends StatelessWidget {
  const _TimeSlotBox({
    required this.label,
    required this.icon,
    required this.active,
    required this.highContrast,
  });

  final String label;
  final IconData icon;
  final bool active;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = active
        ? (highContrast ? scheme.onSurface : AppTheme.brandPrimary)
        : (highContrast ? scheme.surface : const Color(0xFFF3F6F5));
    final fg = active
        ? (highContrast ? scheme.surface : Colors.white)
        : (highContrast ? scheme.onSurface.withValues(alpha: 0.6) : const Color(0xFF647A76));

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active
              ? (highContrast ? scheme.onSurface : AppTheme.brandPrimary)
              : (highContrast ? scheme.onSurface.withValues(alpha: 0.4) : const Color(0xFFD5E3DF)),
          width: active ? (highContrast ? 3 : 2) : 1,
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: fg,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            active ? '✓ Принимать' : 'Пропуск',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

class _KeyValueInstructionRow extends StatelessWidget {
  const _KeyValueInstructionRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.highContrast,
  });

  final IconData icon;
  final String label;
  final String value;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          size: 22,
          color: highContrast ? scheme.onSurface : AppTheme.brandPrimary,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: DefaultTextStyle.of(context).style.copyWith(
                    fontSize: 15,
                    height: 1.4,
                  ),
              children: [
                TextSpan(
                  text: '$label ',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                TextSpan(
                  text: value,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _GenericComparisonCard extends StatelessWidget {
  const _GenericComparisonCard({
    required this.match,
    required this.highContrast,
    required this.onReplaceAndAdd,
  });

  final GenericMatch match;
  final bool highContrast;
  final VoidCallback onReplaceAndAdd;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final Drug generic = match.generic;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: highContrast ? scheme.onSurface : AppTheme.savingsGreen,
          width: 2.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.savings_rounded,
                  size: 26,
                  color: highContrast ? scheme.onSurface : AppTheme.savingsGreen,
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'Можно купить дешевле (точный аналог)',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Препарат «${generic.displayName}» (${generic.country}) содержит точно такое же '
              'действующее вещество (${generic.inn}, ${generic.dosage}) и действует так же, '
              'но стоит от ${formatTenge(match.genericMinPrice)} вместо ${formatTenge(match.originalMinPrice)}.',
              style: const TextStyle(fontSize: 15, height: 1.4, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: onReplaceAndAdd,
              icon: const Icon(Icons.swap_horiz_rounded),
              label: Text(
                'Взять аналог и сэкономить ${formatTenge(match.unitSaving)}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

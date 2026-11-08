import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/domain/models/market_snapshot.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/iin_validator.dart';
import '../../../core/widgets/accessibility_app_bar.dart';
import '../../auth/presentation/damumed_auth_sheet.dart';
import '../../profile_accessibility/domain/accessibility_settings.dart';
import '../domain/cart_item.dart';
import '../domain/generic_matcher.dart';
import '../domain/order_pricing.dart';
import '../domain/smart_cart_scenario.dart';

/// Удобный и понятный экран «Корзина»:
/// 1. Сначала — **Ваши лекарства** (с понятной подписью «для чего», кнопками `−`/`+` и заменой на дешёвый аналог в 1 нажатие).
/// 2. Затем — **Как вам удобнее заказать** (Самая низкая цена / Из одной аптеки / Быстрее всего).
/// 3. Если есть рецептурные препараты — простая проверка по ИИН или бронь в аптеке.
/// 4. Понятный итог чека и две крупные кнопки: **«Оформить доставку»** и **«Попросить близких оплатить»**.
class SmartCartScreen extends ConsumerStatefulWidget {
  const SmartCartScreen({super.key});

  @override
  ConsumerState<SmartCartScreen> createState() => _SmartCartScreenState();
}

class _SmartCartScreenState extends ConsumerState<SmartCartScreen> {
  late final TextEditingController _iinController;
  bool _isCheckingRx = false;
  String? _iinError;

  @override
  void initState() {
    super.initState();
    final patientIin = ref.read(userProfileProvider).patient.iin;
    _iinController = TextEditingController(text: patientIin);
  }

  @override
  void dispose() {
    _iinController.dispose();
    super.dispose();
  }

  Future<void> _verifyEPrescription() async {
    final err = IinValidator.validate(_iinController.text);
    if (err != null) {
      setState(() => _iinError = err);
      return;
    }
    setState(() {
      _iinError = null;
      _isCheckingRx = true;
    });

    final cart = ref.read(cartProvider);
    final rxDrugs = cart.items.where((i) => i.drug.isRx).map((i) => i.drug).toList();
    final service = ref.read(ePrescriptionServiceProvider);
    final result = await service.verifyByIin(
      iin: _iinController.text,
      rxDrugs: rxDrugs,
    );

    if (!mounted) return;
    ref.read(cartProvider.notifier).applyRxVerification(result);
    setState(() => _isCheckingRx = false);

    final matchedCount = result.matchedByDrugId.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          matchedCount > 0
              ? 'Найдено и подтверждено электронных рецептов: $matchedCount'
              : 'Электронные рецепты не найдены. Вы можете забронировать лекарства в аптеке.',
        ),
      ),
    );
  }

  void _sendToCaregiver(BuildContext context, OrderPricing pricing) {
    final request = ref.read(caregiverRequestProvider.notifier).createFromCurrentCart();
    final profile = ref.read(userProfileProvider);
    final shareText = request.buildShareMessage(totalAmount: pricing.total);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.family_restroom_rounded, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Отправлено близкому: ${profile.caregiver.title}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Ссылка на вашу корзину (${formatTenge(pricing.total)}) '
              'отправлена для ${profile.caregiver.name} (${profile.caregiver.phone}).',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Theme.of(context).colorScheme.outline, width: 1.5),
              ),
              child: SelectableText(
                shareText,
                style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                Navigator.of(ctx).pop();
                ref.read(accessibilityProvider.notifier).setRole(UserRole.caregiver);
                context.go('/caregiver');
              },
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text('Посмотреть экран родственника (Опекуна)'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: request.deepLinkUrl));
                if (!ctx.mounted) return;
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Ссылка скопирована для отправки в WhatsApp или SMS'),
                  ),
                );
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Скопировать ссылку для WhatsApp / SMS'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final market = ref.watch(marketProvider);
    final settings = ref.watch(accessibilityProvider);
    final smartResult = ref.watch(smartCartResultProvider);
    final activeScenario = ref.watch(activeScenarioProvider);
    final pricing = ref.watch(activeOrderPricingProvider);
    final carePlus = ref.watch(carePlusProvider);
    final isHc = settings.isHighContrast;

    if (cart.items.isEmpty) {
      return Scaffold(
        appBar: const AccessibilityAppBar(title: 'Корзина'),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.shopping_cart_outlined, size: 68),
                const SizedBox(height: 14),
                const Text(
                  'В корзине пока пусто',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Найдите нужные таблетки через поиск, скажите название голосом или сфотографируйте рецепт врача.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, height: 1.35),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: () => context.go('/'),
                  icon: const Icon(Icons.search_rounded),
                  label: const Text('Перейти к выбору лекарств'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AccessibilityAppBar(
        title: 'Корзина (${packsLabel(cart.totalPacks)})',
        extraActions: [
          IconButton(
            tooltip: 'Очистить корзину',
            onPressed: () => ref.read(cartProvider.notifier).clear(),
            icon: const Icon(Icons.delete_outline_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
        children: [
          // ===================================================================
          // ШАГ 1: ВАШИ ЛЕКАРСТВА В КОРЗИНЕ
          // ===================================================================
          const Text(
            'Ваши выбранные лекарства:',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 4),
          const Text(
            'Нажмите на лекарство, чтобы посмотреть для чего оно и когда принимать',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          for (final item in cart.items) ...[
            _CartItemTile(
              item: item,
              market: market,
              highContrast: isHc,
            ),
            const SizedBox(height: 10),
          ],

          // ===================================================================
          // ШАГ 2: КАК ВАМ УДОБНЕЕ ПОЛУЧИТЬ ЗАКАЗ (3 понятных варианта)
          // ===================================================================
          const SizedBox(height: 16),
          const Text(
            'Как вам удобнее собрать заказ?',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          const SizedBox(height: 8),
          for (final type in ScenarioType.values) ...[
            _ScenarioSelectorCard(
              scenario: smartResult[type],
              selected: cart.selectedScenario == type,
              highContrast: isHc,
              onSelect: () => ref.read(cartProvider.notifier).selectScenario(type),
            ),
            const SizedBox(height: 10),
          ],

          // Понятный блок из какой аптеки привезут лекарства
          if (activeScenario.isAvailable) ...[
            const SizedBox(height: 6),
            for (var idx = 0; idx < activeScenario.allocations.length; idx++) ...[
              _PharmacyAllocationCard(
                index: idx + 1,
                totalPharmacies: activeScenario.allocations.length,
                allocation: activeScenario.allocations[idx],
                highContrast: isHc,
              ),
              const SizedBox(height: 8),
            ],
          ] else if (activeScenario.missingItems.isNotEmpty) ...[
            const SizedBox(height: 6),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  activeScenario.unavailableReason ??
                      'Выбранное количество превышает запас в одной аптеке. Уменьшите количество упаковок.',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: isHc ? null : AppTheme.rxBadgeColor,
                  ),
                ),
              ),
            ),
          ],

          // ===================================================================
          // ШАГ 3: РЕЦЕПТУРНЫЕ ЛЕКАРСТВА (если есть в корзине)
          // ===================================================================
          if (cart.hasRxItems) ...[
            const SizedBox(height: 14),
            _RxResolutionSection(
              cart: cart,
              iinController: _iinController,
              iinError: _iinError,
              isChecking: _isCheckingRx,
              highContrast: isHc,
              onVerifyIin: _verifyEPrescription,
              onReserveAll: () {
                ref.read(cartProvider.notifier).reserveAllPendingRx();
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Лекарства отложены по низкой цене в аптеке на 48 часов',
                    ),
                  ),
                );
              },
            ),
          ],

          // ===================================================================
          // ШАГ 4: ИТОГОВЫЙ ЧЕК И КНОПКИ ОФОРМЛЕНИЯ
          // ===================================================================
          const SizedBox(height: 16),
          _UnitEconomicsCard(
            pricing: pricing,
            carePlusActive: carePlus.isActive,
            highContrast: isHc,
            onToggleCarePlus: (v) =>
                ref.read(carePlusProvider.notifier).toggleSubscription(v),
          ),

          const SizedBox(height: 18),
          Semantics(
            button: true,
            label: 'Оформить доставку на дом. Итого к оплате ${spokenTenge(pricing.payableNow)}',
            excludeSemantics: true,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(68),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              onPressed: activeScenario.isAvailable
                  ? () {
                      ref.read(lastCompletedOrderProvider.notifier).clear();
                      context.go('/checkout');
                    }
                  : null,
              icon: const Icon(Icons.local_shipping_rounded, size: 28),
              label: Text(
                'Оформить доставку · ${formatTenge(pricing.payableNow)}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            button: true,
            label: 'Отправить на оплату родственнику. Сумма ${spokenTenge(pricing.total)}',
            excludeSemantics: true,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(64),
                side: BorderSide(
                  color: isHc
                      ? Theme.of(context).colorScheme.onSurface
                      : AppTheme.brandSecondary,
                  width: 2.5,
                ),
              ),
              onPressed: () => _sendToCaregiver(context, pricing),
              icon: const Icon(Icons.family_restroom_rounded, size: 28),
              label: const Text(
                'Попросить близких проверить и оплатить',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CartItemTile extends ConsumerWidget {
  const _CartItemTile({
    required this.item,
    required this.market,
    required this.highContrast,
  });

  final CartItem item;
  final MarketSnapshot market;
  final bool highContrast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final drug = item.drug;
    final minPrice = market.minPrice(drug.id) ?? 0;
    final genericMatch = GenericMatcher.findCheaperGeneric(
      drug,
      market,
      quantity: item.quantity,
    );
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => context.go('/drug/${drug.id}'),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final stackItemHeader =
                      constraints.maxWidth < 310 || textScale > 1.3;
                  final infoCol = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        drug.displayName,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        drug.humanPurpose,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: highContrast
                              ? scheme.onSurface
                              : AppTheme.brandPrimary,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '⏰ ${drug.usage} · Вещество: ${drug.inn}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        switch (item.rxStatus) {
                          RxStatus.notRequired => '✓ Без рецепта',
                          RxStatus.pending =>
                            'Нужен рецепт (проверьте ниже по ИИН или забронируйте)',
                          RxStatus.verified =>
                            '✓ Электронный рецепт подтверждён (${item.ePrescriptionNumber})',
                          RxStatus.reserved =>
                            '✓ Отложено в аптеке по низкой цене',
                        },
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: highContrast
                              ? null
                              : (item.needsRxDecision
                                  ? AppTheme.rxBadgeColor
                                  : AppTheme.savingsGreen),
                        ),
                      ),
                    ],
                  );
                  final priceCol = Column(
                    crossAxisAlignment: stackItemHeader
                        ? CrossAxisAlignment.start
                        : CrossAxisAlignment.end,
                    children: [
                      Text(
                        formatTenge(minPrice * item.quantity),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Инструкция →',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  );
                  if (stackItemHeader) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        infoCol,
                        const SizedBox(height: 8),
                        priceCol,
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: infoCol),
                      const SizedBox(width: 10),
                      priceCol,
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 12),

            // Крупные кнопки количества (адаптивно переносятся на узких экранах и при 200% шрифте)
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Semantics(
                      button: true,
                      label: 'Уменьшить количество ${drug.displayName}',
                      excludeSemantics: true,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(52, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () => ref
                            .read(cartProvider.notifier)
                            .setQuantity(drug.id, item.quantity - 1),
                        child: const Icon(Icons.remove_rounded),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: Text(
                        '${item.quantity} уп.',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'Увеличить количество ${drug.displayName}',
                      excludeSemantics: true,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(52, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        onPressed: () => ref
                            .read(cartProvider.notifier)
                            .setQuantity(drug.id, item.quantity + 1),
                        child: const Icon(Icons.add_rounded),
                      ),
                    ),
                  ],
                ),
                TextButton.icon(
                  onPressed: () => ref.read(cartProvider.notifier).removeDrug(drug.id),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Убрать'),
                ),
              ],
            ),

            // Выгодный аналог прямо внутри карточки корзины
            if (genericMatch != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: highContrast ? null : AppTheme.savingsGreenSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: highContrast
                        ? Theme.of(context).colorScheme.onSurface
                        : AppTheme.savingsGreen,
                    width: 2,
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                    final stackGeneric =
                        constraints.maxWidth < 310 || textScale > 1.3;
                    final infoRow = Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.savings_rounded,
                          color: highContrast
                              ? scheme.onSurface
                              : AppTheme.savingsGreen,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Есть точный аналог «${genericMatch.generic.displayName}» дешевле на ${formatTenge(genericMatch.totalSaving)}',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    );
                    final replaceBtn = FilledButton.tonal(
                      onPressed: () => ref
                          .read(cartProvider.notifier)
                          .replaceWithGeneric(genericMatch),
                      child: const Text(
                        'Заменить',
                        style: TextStyle(fontWeight: FontWeight.w900),
                      ),
                    );
                    if (stackGeneric) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          infoRow,
                          const SizedBox(height: 8),
                          replaceBtn,
                        ],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: infoRow),
                        const SizedBox(width: 8),
                        replaceBtn,
                      ],
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ScenarioSelectorCard extends StatelessWidget {
  const _ScenarioSelectorCard({
    required this.scenario,
    required this.selected,
    required this.highContrast,
    required this.onSelect,
  });

  final SmartCartScenario scenario;
  final bool selected;
  final bool highContrast;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final available = scenario.isAvailable;

    return Semantics(
      button: true,
      selected: selected,
      label: available
          ? '${scenario.type.title}. Сумма: ${spokenTenge(scenario.total)}, доставка ${minutesLabel(scenario.etaMinutes)}.'
          : '${scenario.type.title} недоступно',
      excludeSemantics: true,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outline,
            width: selected ? (highContrast ? 4.5 : 3) : (highContrast ? 2.5 : 1.5),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: available ? onSelect : null,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(scenario.type.icon, size: 28, color: scheme.primary),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            scenario.type.title,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (available)
                      Text(
                        formatTenge(scenario.total),
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                          color: highContrast
                              ? scheme.onSurface
                              : AppTheme.brandPrimary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                if (available)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _MiniPill(
                        text: scenario.pharmacyCount == 1
                            ? '🏥 1 аптека (${scenario.allocations.first.pharmacy.name})'
                            : '🏥 ${scenario.pharmacyCount} соседние аптеки',
                      ),
                      _MiniPill(
                        text: '🚚 Привезут за ~${scenario.etaMinutes} мин',
                      ),
                      if (scenario.aggregatorSavings > 0)
                        _MiniPill(
                          text: '💰 Выгода ${formatTenge(scenario.aggregatorSavings)}',
                        ),
                    ],
                  )
                else
                  Text(
                    scenario.unavailableReason ?? '',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniPill extends StatelessWidget {
  const _MiniPill({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.5)),
      ),
      child: Text(
        text,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class _PharmacyAllocationCard extends StatelessWidget {
  const _PharmacyAllocationCard({
    required this.index,
    required this.totalPharmacies,
    required this.allocation,
    required this.highContrast,
  });

  final int index;
  final int totalPharmacies;
  final PharmacyAllocation allocation;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    final p = allocation.pharmacy;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.local_pharmacy_rounded, size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    totalPharmacies > 1
                        ? 'Аптека $index: ${p.name} (${p.address})'
                        : 'Аптека: ${p.name} (${p.address})',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                ),
                Text(
                  '~${allocation.etaMinutes} мин',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final line in allocation.lines)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '• ${line.item.drug.displayName} × ${line.item.quantity} уп.',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      formatTenge(line.total),
                      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RxResolutionSection extends StatelessWidget {
  const _RxResolutionSection({
    required this.cart,
    required this.iinController,
    required this.iinError,
    required this.isChecking,
    required this.highContrast,
    required this.onVerifyIin,
    required this.onReserveAll,
  });

  final CartState cart;
  final TextEditingController iinController;
  final String? iinError;
  final bool isChecking;
  final bool highContrast;
  final VoidCallback onVerifyIin;
  final VoidCallback onReserveAll;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: highContrast ? scheme.onSurface : AppTheme.rxBadgeColor,
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.medical_information_rounded, size: 26),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'В корзине есть лекарства по рецепту',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Для доставки на дом проверьте электронный рецепт по ИИН или просто отложите лекарства в аптеке по низкой цене:',
              style: TextStyle(fontSize: 14, height: 1.35),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: iinController,
              keyboardType: TextInputType.number,
              maxLength: 12,
              decoration: InputDecoration(
                labelText: 'Ваш ИИН (12 цифр)',
                errorText: iinError,
                counterText: '',
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: isChecking ? null : onVerifyIin,
              icon: isChecking
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    )
                  : const Icon(Icons.verified_user_rounded),
              label: const Text('Проверить электронный рецепт по ИИН'),
            ),
            const SizedBox(height: 8),
            FilledButton.tonalIcon(
              onPressed: () => showDamumedAuthSheet(context),
              icon: const Icon(Icons.local_hospital_rounded),
              label: const Text('Войти через Damumed / ИИН (мед. карта РК)'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onReserveAll,
              icon: const Icon(Icons.bookmark_added_rounded),
              label: const Text(
                'Отложить в аптеке (бронь на 48 часов)',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _UnitEconomicsCard extends StatelessWidget {
  const _UnitEconomicsCard({
    required this.pricing,
    required this.carePlusActive,
    required this.highContrast,
    required this.onToggleCarePlus,
  });

  final OrderPricing pricing;
  final bool carePlusActive;
  final bool highContrast;
  final ValueChanged<bool> onToggleCarePlus;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Итого по заказу:',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            _PriceRow(
              label: 'Лекарства',
              value: formatTenge(pricing.drugsTotal),
              bold: true,
            ),
            _PriceRow(
              label: carePlusActive
                  ? 'Доставка курьером (по подписке «Забота Плюс»)'
                  : 'Доставка курьером до двери',
              value: pricing.deliveryFee == 0 ? 'Бесплатно' : formatTenge(pricing.deliveryFee),
            ),
            _PriceRow(
              label: 'Сервисный сбор',
              value: pricing.serviceFee == 0 ? '0 ₸' : formatTenge(pricing.serviceFee),
            ),
            if (pricing.reservedTotal > 0)
              _PriceRow(
                label: 'Оплата в аптеке по брони (рецептурные)',
                value: '−${formatTenge(pricing.reservedTotal)}',
              ),
            if (pricing.totalSavings > 0)
              _PriceRow(
                label: 'Ваша экономия (сравнение цен + аналоги)',
                value: '−${formatTenge(pricing.totalSavings)}',
                highlightGreen: !highContrast,
              ),
            const Divider(height: 22),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                const Text(
                  'К ОПЛАТЕ',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                ),
                Text(
                  formatTenge(pricing.payableNow),
                  style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w900),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Бесплатная доставка «Забота Плюс» (${formatTenge(AppConstants.carePlusMonthlyPrice)}/мес)',
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
              ),
              subtitle: const Text(
                'Убирает стоимость доставки и сервисный сбор + напоминает о приёме таблеток',
              ),
              value: carePlusActive,
              onChanged: onToggleCarePlus,
            ),
          ],
        ),
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.label,
    required this.value,
    this.bold = false,
    this.highlightGreen = false,
  });

  final String label;
  final String value;
  final bool bold;
  final bool highlightGreen;

  @override
  Widget build(BuildContext context) {
    final color = highlightGreen ? AppTheme.savingsGreen : null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 15,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 16,
              fontWeight: bold || highlightGreen ? FontWeight.w900 : FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

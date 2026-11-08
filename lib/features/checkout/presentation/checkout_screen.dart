import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/accessibility_app_bar.dart';
import '../../profile_accessibility/domain/accessibility_settings.dart';
import '../../smart_cart/domain/cart_item.dart';
import '../domain/checkout_models.dart';

/// Экран оформления заказа (Checkout):
/// 1. Чекбоксы специальных инструкций для курьера (инклюзивная доставка «В руки»):
///    - 🔇 «Слабослышащий клиент — не звонить, только писать в чат / стучать в дверь».
///    - ♿ «Маломобильный клиент — увеличенное время ожидания у двери (до 10 мин), обязательный подъем на этаж».
///    - 👁️ «Незрячий клиент — озвучить список препаратов и сроки годности при передаче».
/// 2. 3 способа оплаты (для снятия барьера недоверия у пожилых):
///    - Оплата Опекуном (удаленная ссылка).
///    - Kaspi Pay / Банковская карта онлайн.
///    - Оплата при получении (наличными или QR-кодом курьеру после проверки упаковок).
class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _noteController = TextEditingController(
      text: ref.read(inclusiveDeliveryProvider).customCourierNote,
    );
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  void _submitOrder() {
    final profile = ref.read(userProfileProvider);
    final scenario = ref.read(activeScenarioProvider);
    final pricing = ref.read(activeOrderPricingProvider);
    final delivery = ref.read(inclusiveDeliveryProvider);
    final payment = ref.read(selectedPaymentMethodProvider);
    final cart = ref.read(cartProvider);

    final hasReservedRx = cart.items.any((i) => i.rxStatus == RxStatus.reserved);
    final orderNumber = 'KZ-${240900 + DateTime.now().second * 7}';

    if (payment == PaymentMethodType.caregiverLink) {
      ref.read(caregiverRequestProvider.notifier).createFromCurrentCart();
    }

    final completed = CompletedOrder(
      orderNumber: orderNumber,
      createdAt: DateTime.now(),
      scenario: scenario,
      pricing: pricing,
      deliveryOptions: delivery,
      paymentMethod: payment,
      recipientAddress: profile.patient.address,
      reservationCode: hasReservedRx ? 'RX-BRON-7741' : null,
      sentToCaregiverName:
          payment == PaymentMethodType.caregiverLink ? profile.caregiver.name : null,
    );

    ref.read(lastCompletedOrderProvider.notifier).setOrder(completed);
    final msg =
        'Заказ номер $orderNumber успешно оформлен на сумму ${spokenTenge(pricing.payableNow)}';
    announceForAccessibility(
      msg,
      enabled: ref.read(accessibilityProvider).voiceAnnouncementsEnabled,
    );
    if (ref.read(accessibilityProvider).voiceAnnouncementsEnabled) {
      ref.read(ttsProvider.notifier).speak(msg, title: 'Заказ №$orderNumber оформлен');
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider);
    final scenario = ref.watch(activeScenarioProvider);
    final pricing = ref.watch(activeOrderPricingProvider);
    final delivery = ref.watch(inclusiveDeliveryProvider);
    final payment = ref.watch(selectedPaymentMethodProvider);
    final completedOrder = ref.watch(lastCompletedOrderProvider);
    final cart = ref.watch(cartProvider);
    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;

    if (completedOrder != null) {
      return _OrderSuccessView(
        order: completedOrder,
        onBackToCatalog: () {
          ref.read(lastCompletedOrderProvider.notifier).clear();
          context.go('/');
        },
        onOpenCaregiver: () {
          ref.read(accessibilityProvider.notifier).setRole(UserRole.caregiver);
          context.go('/caregiver');
        },
      );
    }

    if (cart.items.isEmpty) {
      return Scaffold(
        appBar: const AccessibilityAppBar(
          title: 'Инклюзивная доставка и оплата',
          fallbackBackRoute: '/cart',
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.shopping_cart_outlined, size: 64),
                const SizedBox(height: 12),
                const Text(
                  'Корзина пуста',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Добавьте лекарства в корзину перед оформлением доставки.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => context.go('/'),
                  icon: const Icon(Icons.search_rounded),
                  label: const Text('Перейти к поиску лекарств'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: const AccessibilityAppBar(
        title: 'Инклюзивная доставка и оплата',
        fallbackBackRoute: '/cart',
      ),
      body: Column(
        children: [
          const VoiceoverPlayerBar(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
              children: [
                // Адрес получателя и выбранный сценарий
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Адрес доставки «В руки»',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${profile.patient.name} · ${profile.patient.phone}\n'
                          '${profile.patient.address} (${profile.patient.floor} этаж'
                          '${profile.patient.hasElevator ? ", есть лифт" : ", без лифта"})',
                          style: const TextStyle(
                            fontSize: 15,
                            height: 1.35,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Сценарий: ${scenario.type.title} · Ожидание курьера ~${scenario.etaMinutes} мин',
                          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Чекбоксы специальных инструкций для курьера
                const Text(
                  'Специальные инструкции для курьера (инклюзивная доставка «В руки»):',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                _InclusiveOptionTile(
                  emoji: '🔇',
                  title:
                      'Слабослышащий клиент — не звонить, только писать в чат / стучать в дверь',
                  subtitle:
                      'У курьера блокируется голосовой вызов и включается текстовый чат с уведомлением о прибытии',
                  value: delivery.hearingImpaired,
                  highContrast: isHc,
                  onChanged: (v) =>
                      ref.read(inclusiveDeliveryProvider.notifier).toggleHearing(v),
                ),
                const SizedBox(height: 10),
                _InclusiveOptionTile(
                  emoji: '♿',
                  title:
                      'Маломобильный клиент — увеличенное время ожидания у двери (до 10 мин), обязательный подъем на этаж',
                  subtitle:
                      'Курьер поднимется до квартиры даже без лифта и спокойно подождёт, пока вы откроете дверь',
                  value: delivery.mobilityImpaired,
                  highContrast: isHc,
                  onChanged: (v) =>
                      ref.read(inclusiveDeliveryProvider.notifier).toggleMobility(v),
                ),
                const SizedBox(height: 10),
                _InclusiveOptionTile(
                  emoji: '👁️',
                  title:
                      'Незрячий клиент — озвучить список препаратов и сроки годности при передаче',
                  subtitle:
                      'При вручении заказа курьер по чек-листу вслух зачитает название, дозировку и срок годности каждой упаковки',
                  value: delivery.visuallyImpaired,
                  highContrast: isHc,
                  onChanged: (v) =>
                      ref.read(inclusiveDeliveryProvider.notifier).toggleVisually(v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _noteController,
                  onChanged: (v) =>
                      ref.read(inclusiveDeliveryProvider.notifier).setCustomNote(v),
                  decoration: const InputDecoration(
                    labelText: 'Дополнительный комментарий для курьера (код домофона и т.д.)',
                  ),
                ),

                // Способы оплаты (для снятия барьера недоверия у пожилых)
                const SizedBox(height: 20),
                const Text(
                  'Способ оплаты (безопасная сделка):',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                for (final method in PaymentMethodType.values) ...[
                  _PaymentMethodCard(
                    method: method,
                    selected: payment == method,
                    highContrast: isHc,
                    onSelect: () =>
                        ref.read(selectedPaymentMethodProvider.notifier).select(method),
                  ),
                  const SizedBox(height: 10),
                ],

                // Итоговая плашка и кнопка подтверждения заказа
                const SizedBox(height: 10),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [
                            const Text(
                              'Итого к оплате:',
                              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                            ),
                            Text(
                              formatTenge(pricing.payableNow),
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        if (pricing.totalSavings > 0) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Вы сэкономили ${formatTenge(pricing.totalSavings)} благодаря Умной корзине и аналогам по МНН',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: isHc ? null : AppTheme.savingsGreen,
                            ),
                          ),
                        ],
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(68),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                          ),
                          onPressed: _submitOrder,
                          icon: const Icon(Icons.check_circle_rounded, size: 28),
                          label: Text(
                            payment == PaymentMethodType.caregiverLink
                                ? 'Отправить заказ Опекуну на оплату'
                                : 'Подтвердить заказ · ${formatTenge(pricing.payableNow)}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InclusiveOptionTile extends StatelessWidget {
  const _InclusiveOptionTile({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.highContrast,
    required this.onChanged,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final bool value;
  final bool highContrast;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      checked: value,
      label: '$title. $subtitle',
      excludeSemantics: true,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: value ? scheme.primary : scheme.outline,
            width: value ? (highContrast ? 4 : 2.5) : 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(emoji, style: const TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        subtitle,
                        style: const TextStyle(fontSize: 13, height: 1.3),
                      ),
                    ],
                  ),
                ),
                Checkbox(
                  value: value,
                  onChanged: (v) => onChanged(v ?? false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PaymentMethodCard extends StatelessWidget {
  const _PaymentMethodCard({
    required this.method,
    required this.selected,
    required this.highContrast,
    required this.onSelect,
  });

  final PaymentMethodType method;
  final bool selected;
  final bool highContrast;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: 'Способ оплаты: ${method.title}. ${method.subtitle}',
      excludeSemantics: true,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outline,
            width: selected ? (highContrast ? 4 : 3) : 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onSelect,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(method.icon, size: 30),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        method.title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                      ),
                      const SizedBox(height: 4),
                      Text(method.subtitle, style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                ),
                if (selected) const Icon(Icons.check_circle_rounded, size: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderSuccessView extends StatelessWidget {
  const _OrderSuccessView({
    required this.order,
    required this.onBackToCatalog,
    required this.onOpenCaregiver,
  });

  final CompletedOrder order;
  final VoidCallback onBackToCatalog;
  final VoidCallback onOpenCaregiver;

  @override
  Widget build(BuildContext context) {
    final instructions = order.deliveryOptions.activeInstructions;
    return Scaffold(
      appBar: const AccessibilityAppBar(title: 'Заказ оформлен'),
      body: Column(
        children: [
          const VoiceoverPlayerBar(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Icon(Icons.verified_rounded, size: 60),
                        const SizedBox(height: 12),
                        Text(
                          'Заказ №${order.orderNumber} принят!',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Сценарий: ${order.scenario.type.title}\n'
                          'Аптеки: ${order.scenario.pharmaciesSummary}\n'
                          'Сумма к оплате: ${formatTenge(order.pricing.payableNow)}\n'
                          'Способ оплаты: ${order.paymentMethod.title}',
                          style: const TextStyle(
                            fontSize: 16,
                            height: 1.4,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (order.reservationCode != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Код брони рецептурных препаратов в аптеке (на 48 ч): ${order.reservationCode}',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                        if (instructions.isNotEmpty) ...[
                          const Divider(height: 24),
                          const Text(
                            'Передано курьеру для доставки «В руки»:',
                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 6),
                          for (final line in instructions)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Text('• $line', style: const TextStyle(fontSize: 15)),
                            ),
                        ],
                        const SizedBox(height: 20),
                        if (order.sentToCaregiverName != null) ...[
                          FilledButton.icon(
                            onPressed: onOpenCaregiver,
                            icon: const Icon(Icons.family_restroom_rounded),
                            label: Text(
                              'Перейти в Режим Опекуна (${order.sentToCaregiverName})',
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        OutlinedButton.icon(
                          onPressed: onBackToCatalog,
                          icon: const Icon(Icons.home_rounded),
                          label: const Text('Вернуться на главный экран'),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

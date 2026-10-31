import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/accessibility_app_bar.dart';
import '../../profile_accessibility/domain/accessibility_settings.dart';
import '../domain/caregiver_request.dart';

/// Дашборд «Режим Опекуна» («Семейный аккаунт: Пациент — Опекун»):
/// * Присланная родителем корзина (и фото рецепта) с поддержкой Deep Link (`?req=...&items=...`).
/// * Автоматическая проверка лекарственной совместимости (по МНН) и подбор сертифицированных аналогов.
/// * Оплата в 1 клик (Kaspi Pay / банковская карта).
/// * Управление подпиской «Забота Плюс» (1 500 ₸/мес: бесплатная доставка регулярных лекарств,
///   трекер приёма таблеток и автозаказ по минимальной цене месяца).
class CaregiverDashboardScreen extends ConsumerStatefulWidget {
  const CaregiverDashboardScreen({
    super.key,
    this.deepLinkItemsPayload,
    this.deepLinkScenario,
  });

  final String? deepLinkItemsPayload;
  final String? deepLinkScenario;

  @override
  ConsumerState<CaregiverDashboardScreen> createState() =>
      _CaregiverDashboardScreenState();
}

class _CaregiverDashboardScreenState extends ConsumerState<CaregiverDashboardScreen> {
  @override
  void initState() {
    super.initState();
    final payload = widget.deepLinkItemsPayload;
    if (payload != null && payload.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(cartProvider.notifier).importFromDeepLinkPayload(payload);
        ref.read(caregiverRequestProvider.notifier).createFromCurrentCart();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider);
    final cart = ref.watch(cartProvider);
    final market = ref.watch(marketProvider);
    final request = ref.watch(caregiverRequestProvider);
    final pricing = ref.watch(activeOrderPricingProvider);
    final scenario = ref.watch(activeScenarioProvider);
    final carePlus = ref.watch(carePlusProvider);
    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;

    final interactions = CaregiverSafetyAnalyzer.analyzeInteractions(cart.items);
    final availableGenerics =
        CaregiverSafetyAnalyzer.findAvailableGenerics(cart.items, market);

    return Scaffold(
      appBar: const AccessibilityAppBar(
        title: 'Кабинет Опекуна',
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
        children: [
          // Шапка семейной связки «Опекун <-> Пациент»
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.favorite_rounded, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Семейный аккаунт: ${profile.caregiver.name} (${profile.caregiver.relation})',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Пациент на попечении: ${profile.patient.name} · ${profile.patient.phone}\n'
                    'Адрес доставки: ${profile.patient.address}',
                    style: const TextStyle(fontSize: 14, height: 1.35, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      ref.read(accessibilityProvider.notifier).setRole(UserRole.patient);
                      context.go('/');
                    },
                    icon: const Icon(Icons.swap_horiz_rounded),
                    label: const Text('Переключить в Режим Пациента'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 1. Присланная родителем корзина и фото рецепта
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.notifications_active_rounded, size: 26),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Заявка ${request.id} от ${request.patientName}',
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                        ),
                      ),
                      Chip(label: Text(request.status.title)),
                    ],
                  ),
                  if (request.noteFromPatient != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Сообщение: «${request.noteFromPatient}»',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ],
                  if (request.hasPrescriptionPhoto) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outline,
                          width: 1.5,
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.receipt_long_rounded, size: 24),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Прикреплён бланк рецепта: ГП №5 г. Алматы, врач Ахметова Г. С.',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Divider(height: 22),
                  Text(
                    'Состав корзины (${cart.totalPacks} уп.) · Сценарий: ${scenario.type.title}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  for (final item in cart.items)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '• ${item.drug.displayName} (${item.drug.inn}) × ${item.quantity} уп.',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                            ),
                          ),
                          Text(
                            formatTenge((market.minPrice(item.drug.id) ?? 0) * item.quantity),
                            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 2. Проверка совместимости и сертифицированных аналогов (по МНН)
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.health_and_safety_rounded, size: 26),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Проверка совместимости и аналогов (МНН)',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (interactions.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isHc ? null : const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isHc
                              ? Theme.of(context).colorScheme.onSurface
                              : AppTheme.savingsGreen,
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.check_circle_rounded),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Опасных межлекарственных взаимодействий между препаратами в корзине не обнаружено.',
                              style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final warning in interactions) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isHc ? null : const Color(0xFFFDECEA),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isHc
                                ? Theme.of(context).colorScheme.onSurface
                                : AppTheme.rxBadgeColor,
                            width: 2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${warning.severity.title}: ${warning.drugA.tradeName} + ${warning.drugB.tradeName}',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                            ),
                            const SizedBox(height: 4),
                            Text(warning.description),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  if (availableGenerics.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'Доступные сертифицированные аналоги РК (можно заменить перед оплатой):',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 8),
                    for (final match in availableGenerics) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: OutlinedButton.icon(
                          onPressed: () => ref
                              .read(caregiverRequestProvider.notifier)
                              .replaceItemWithGeneric(match),
                          icon: const Icon(Icons.swap_horiz_rounded),
                          label: Text(
                            '${match.original.tradeName} → ${match.generic.tradeName} '
                            '(сэкономить ${formatTenge(match.totalSaving)})',
                          ),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),

          // 3. Оплата в 1 клик (Kaspi Pay / Банковская карта)
          const SizedBox(height: 14),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'К оплате за заказ близкого',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                        ),
                      ),
                      Text(
                        formatTenge(pricing.payableNow),
                        style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Экономия по Умной корзине и дженерикам: ${formatTenge(pricing.totalSavings)} · '
                    'Доставка курьером в руки ~${scenario.etaMinutes} мин',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 14),
                  if (request.isPaid)
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: isHc ? null : const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isHc
                              ? Theme.of(context).colorScheme.onSurface
                              : AppTheme.savingsGreen,
                          width: 2,
                        ),
                      ),
                      child: Text(
                        'Заказ оплачен (${request.paymentMethodTitle}). '
                        'Курьер доставит лекарства лично в руки получателю ${request.patientName}.',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                      ),
                    )
                  else ...[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(64),
                        backgroundColor: isHc ? null : const Color(0xFFD9232E),
                      ),
                      onPressed: () {
                        ref
                            .read(caregiverRequestProvider.notifier)
                            .markPaid('Kaspi Pay (в 1 клик)');
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              'Оплачено ${formatTenge(pricing.payableNow)} через Kaspi Pay! '
                              'Родитель получил уведомление о выезде курьера.',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.qr_code_2_rounded, size: 28),
                      label: Text(
                        'Оплатить в 1 клик через Kaspi Pay · ${formatTenge(pricing.payableNow)}',
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                      ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(60),
                      ),
                      onPressed: () {
                        ref
                            .read(caregiverRequestProvider.notifier)
                            .markPaid('Банковская карта Visa / Mastercard');
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Заказ успешно оплачен банковской картой!'),
                          ),
                        );
                      },
                      icon: const Icon(Icons.credit_card_rounded),
                      label: const Text('Оплатить банковской картой онлайн'),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // 4. Управление подпиской «Забота Плюс» (1 500 ₸/мес)
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.volunteer_activism_rounded, size: 28),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Подписка «Забота Плюс» · ${formatTenge(AppConstants.carePlusMonthlyPrice)}/мес',
                          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '• Бесплатная доставка регулярных лекарств и сервисный сбор 0 ₸\n'
                    '• Трекер приёма таблеток с уведомлениями для родителя и опекуна\n'
                    '• Автозаказ хронических препаратов по минимальной цене месяца',
                    style: TextStyle(fontSize: 14, height: 1.4, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      carePlus.isActive ? 'Подписка активна' : 'Подключить «Забота Плюс»',
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                    ),
                    subtitle: Text(
                      'Экономия семьи в среднем ${formatTenge(carePlus.monthlySavedAmount)} в месяц',
                    ),
                    value: carePlus.isActive,
                    onChanged: (v) =>
                        ref.read(carePlusProvider.notifier).toggleSubscription(v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Ежемесячный автозаказ по минимальной цене',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    subtitle: Text(
                      'Следующая автодоставка: ${formatDayMonth(carePlus.nextDeliveryDate)}',
                    ),
                    value: carePlus.autoReorderEnabled,
                    onChanged: (v) =>
                        ref.read(carePlusProvider.notifier).toggleAutoReorder(v),
                  ),
                  const Divider(height: 22),
                  const Text(
                    'Трекер приёма таблеток на сегодня (контроль для опекуна):',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in carePlus.pillSchedule)
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: entry.takenToday,
                      onChanged: (_) =>
                          ref.read(carePlusProvider.notifier).togglePillTaken(entry.id),
                      title: Text(
                        '${entry.timeLabel} — ${entry.drugName}',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: Text(entry.dosageInstruction),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

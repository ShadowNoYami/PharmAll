import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/accessibility_app_bar.dart';
import '../../profile_accessibility/domain/accessibility_settings.dart';
import '../../smart_cart/domain/smart_cart_scenario.dart';
import '../domain/caregiver_request.dart';

/// Дашборд «Режим Опекуна» («Семейный аккаунт: Пациент — Опекун»):
/// Оптимизирован под экран телефона без загромождения и переносов текста в узкие колонки.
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

class _CaregiverDashboardScreenState
    extends ConsumerState<CaregiverDashboardScreen> {
  void _applyDeepLinkIfPresent() {
    final payload = widget.deepLinkItemsPayload;
    final rawScenario = widget.deepLinkScenario;
    if (payload != null && payload.isNotEmpty) {
      final parsedScenario =
          rawScenario != null ? ScenarioType.fromName(rawScenario) : null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(cartProvider.notifier).importFromDeepLinkPayload(
              payload,
              scenario: parsedScenario,
            );
        ref.read(caregiverRequestProvider.notifier).createFromCurrentCart();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _applyDeepLinkIfPresent();
  }

  @override
  void didUpdateWidget(covariant CaregiverDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.deepLinkItemsPayload != oldWidget.deepLinkItemsPayload ||
        widget.deepLinkScenario != oldWidget.deepLinkScenario) {
      _applyDeepLinkIfPresent();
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
    final scheme = Theme.of(context).colorScheme;

    final interactions =
        CaregiverSafetyAnalyzer.analyzeInteractions(cart.items);
    final availableGenerics =
        CaregiverSafetyAnalyzer.findAvailableGenerics(cart.items, market);

    return Scaffold(
      appBar: const AccessibilityAppBar(
        title: 'Близкие · Опекун',
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
        children: [
          // 1. Компактная шапка семейной связки «Опекун <-> Пациент»
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: isHc
                              ? scheme.onSurface
                              : AppTheme.brandPrimarySoft,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.favorite_rounded,
                          size: 22,
                          color: isHc ? scheme.surface : AppTheme.brandPrimary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Опекун: ${profile.caregiver.name} (${profile.caregiver.relation})',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              'Пациент: ${profile.patient.name}',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w700,
                                color: isHc
                                    ? scheme.onSurface
                                    : scheme.onSurface.withValues(alpha: 0.75),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: isHc ? scheme.surface : const Color(0xFFF4F8F7),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isHc
                            ? scheme.onSurface
                            : const Color(0xFFD5E3DF),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.phone_rounded, size: 16),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                profile.patient.phone,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Icon(Icons.location_on_rounded, size: 16),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                profile.patient.address,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    onPressed: () {
                      ref
                          .read(accessibilityProvider.notifier)
                          .setRole(UserRole.patient);
                      context.go('/');
                    },
                    icon: const Icon(Icons.swap_horiz_rounded, size: 20),
                    label: const Text(
                      'Переключить в Режим Пациента',
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // 2. Присланная близким корзина и рецепт
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.notifications_active_rounded,
                            size: 22,
                            color: isHc ? scheme.onSurface : AppTheme.brandPrimary,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Заявка ${request.id}',
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      _RequestStatusBadge(
                        status: request.status,
                        highContrast: isHc,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'От: ${request.patientName}',
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (request.noteFromPatient != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isHc
                            ? scheme.surface
                            : AppTheme.brandSecondarySoft,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '«${request.noteFromPatient}»',
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  if (request.hasPrescriptionPhoto) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: scheme.outline,
                          width: 1.2,
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.receipt_long_rounded, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Рецепт прикреплён: ГП №5, врач Ахметова Г. С.',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Divider(height: 18),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Text(
                        'Корзина (${cart.totalPacks} уп.)',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        scenario.type.title,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: isHc ? scheme.onSurface : AppTheme.brandPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final item in cart.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: isHc ? scheme.surface : const Color(0xFFF8FBFA),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isHc
                                ? scheme.onSurface
                                : const Color(0xFFE0ECE9),
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.drug.displayName,
                                    style: const TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    '${item.drug.inn} · ${item.quantity} уп.',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: isHc
                                          ? scheme.onSurface
                                          : scheme.onSurface
                                              .withValues(alpha: 0.7),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              formatTenge(
                                (market.minPrice(item.drug.id) ?? 0) *
                                    item.quantity,
                              ),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // 3. Проверка совместимости и сертифицированных аналогов (по МНН)
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.health_and_safety_rounded,
                        size: 22,
                        color: isHc ? scheme.onSurface : AppTheme.savingsGreen,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Совместимость и аналоги (МНН)',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (interactions.isEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isHc ? null : const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isHc ? scheme.onSurface : AppTheme.savingsGreen,
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.check_circle_rounded, size: 20),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Опасных взаимодействий между лекарствами не обнаружено.',
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final warning in interactions) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isHc ? null : const Color(0xFFFDECEA),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isHc
                                ? scheme.onSurface
                                : AppTheme.rxBadgeColor,
                            width: 2,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${warning.severity.title}: ${warning.drugA.tradeName} + ${warning.drugB.tradeName}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              warning.description,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  if (availableGenerics.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Доступные аналоги дешевле:',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 6),
                    for (final match in availableGenerics)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isHc
                                ? scheme.surface
                                : AppTheme.savingsGreenSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: isHc
                                  ? scheme.onSurface
                                  : AppTheme.savingsGreen.withValues(alpha: 0.5),
                            ),
                          ),
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final textScale =
                                  MediaQuery.textScalerOf(context).scale(1.0);
                              final stackRow =
                                  constraints.maxWidth < 310 || textScale > 1.3;
                              final infoCol = Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${match.original.tradeName} → ${match.generic.tradeName}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    'Выгода ${formatTenge(match.totalSaving)} · ${match.generic.inn}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color: isHc
                                          ? scheme.onSurface
                                          : AppTheme.savingsGreen,
                                    ),
                                  ),
                                ],
                              );
                              final replaceBtn = FilledButton.tonal(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(48, 38),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                ),
                                onPressed: () => ref
                                    .read(caregiverRequestProvider.notifier)
                                    .replaceItemWithGeneric(match),
                                child: const Text(
                                  'Заменить',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              );
                              if (stackRow) {
                                return Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    infoCol,
                                    const SizedBox(height: 8),
                                    replaceBtn,
                                  ],
                                );
                              }
                              return Row(
                                children: [
                                  Expanded(child: infoCol),
                                  const SizedBox(width: 8),
                                  replaceBtn,
                                ],
                              );
                            },
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),

          // 4. Оплата в 1 клик (Kaspi Pay / Банковская карта)
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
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
                        'К оплате за заказ',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        formatTenge(pricing.payableNow),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Экономия: ${formatTenge(pricing.totalSavings)} · '
                    'Доставка курьером ~${scenario.etaMinutes} мин',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (request.isPaid)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isHc ? null : const Color(0xFFE8F5E9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isHc ? scheme.onSurface : AppTheme.savingsGreen,
                          width: 2,
                        ),
                      ),
                      child: Text(
                        'Заказ оплачен (${request.paymentMethodTitle}). '
                        'Курьер доставит лекарства получателю ${request.patientName}.',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    )
                  else ...[
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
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
                      icon: const Icon(Icons.qr_code_2_rounded, size: 24),
                      label: Text(
                        'Kaspi Pay · ${formatTenge(pricing.payableNow)}',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                      onPressed: () {
                        ref
                            .read(caregiverRequestProvider.notifier)
                            .markPaid('Банковская карта Visa / Mastercard');
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Заказ успешно оплачен банковской картой!',
                            ),
                          ),
                        );
                      },
                      icon: const Icon(Icons.credit_card_rounded, size: 20),
                      label: const Text(
                        'Оплатить банковской картой',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),

          // 5. Подписка «Забота Плюс» (1 500 ₸/мес) и трекер таблеток
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.volunteer_activism_rounded,
                            size: 22,
                            color: isHc ? scheme.onSurface : AppTheme.brandPrimary,
                          ),
                          const SizedBox(width: 8),
                          const Flexible(
                            child: Text(
                              'Подписка «Забота Плюс»',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isHc
                              ? scheme.surface
                              : AppTheme.brandPrimarySoft,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${formatTenge(AppConstants.carePlusMonthlyPrice)}/мес',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w900,
                            color: isHc
                                ? scheme.onSurface
                                : AppTheme.brandPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    '• Бесплатная доставка и сервисный сбор 0 ₸\n'
                    '• Трекер приёма лекарств и автозаказ по лучшей цене',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.35,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      carePlus.isActive
                          ? 'Подписка активна'
                          : 'Подключить «Забота Плюс»',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    subtitle: Text(
                      'Экономия ~${formatTenge(carePlus.monthlySavedAmount)} в месяц',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    value: carePlus.isActive,
                    onChanged: (v) => ref
                        .read(carePlusProvider.notifier)
                        .toggleSubscription(v),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Автозаказ по минимальной цене',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    subtitle: Text(
                      'Следующая доставка: ${formatDayMonth(carePlus.nextDeliveryDate)}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    value: carePlus.autoReorderEnabled,
                    onChanged: (v) => ref
                        .read(carePlusProvider.notifier)
                        .toggleAutoReorder(v),
                  ),
                  const Divider(height: 18),
                  const Text(
                    'Приём таблеток сегодня:',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),
                  for (final entry in carePlus.pillSchedule)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => ref
                            .read(carePlusProvider.notifier)
                            .togglePillTaken(entry.id),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isHc
                                ? scheme.surface
                                : (entry.takenToday
                                    ? const Color(0xFFEFFAF3)
                                    : const Color(0xFFF8FBFA)),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isHc
                                  ? scheme.onSurface
                                  : (entry.takenToday
                                      ? AppTheme.savingsGreen
                                          .withValues(alpha: 0.45)
                                      : const Color(0xFFE0ECE9)),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${entry.timeLabel} · ${entry.drugName}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      entry.dosageInstruction,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: isHc
                                            ? scheme.onSurface
                                            : scheme.onSurface
                                                .withValues(alpha: 0.7),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Checkbox(
                                visualDensity: VisualDensity.compact,
                                value: entry.takenToday,
                                onChanged: (_) => ref
                                    .read(carePlusProvider.notifier)
                                    .togglePillTaken(entry.id),
                              ),
                            ],
                          ),
                        ),
                      ),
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

class _RequestStatusBadge extends StatelessWidget {
  const _RequestStatusBadge({
    required this.status,
    required this.highContrast,
  });

  final CaregiverRequestStatus status;
  final bool highContrast;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isPaid = status == CaregiverRequestStatus.paid;
    final shortText = switch (status) {
      CaregiverRequestStatus.pendingReview => 'Ждёт оплаты',
      CaregiverRequestStatus.paid => 'Оплачено ✓',
      CaregiverRequestStatus.pharmacistRequested => 'Фармацевт',
    };

    return Semantics(
      label: status.title,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: highContrast
              ? scheme.surface
              : (isPaid ? AppTheme.savingsGreenSoft : AppTheme.warningAmberSoft),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: highContrast
                ? scheme.onSurface
                : (isPaid ? AppTheme.savingsGreen : AppTheme.warningAmber),
            width: highContrast ? 2 : 1.2,
          ),
        ),
        child: Text(
          shortText,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            color: highContrast
                ? scheme.onSurface
                : (isPaid ? AppTheme.savingsGreen : AppTheme.warningAmber),
          ),
        ),
      ),
    );
  }
}

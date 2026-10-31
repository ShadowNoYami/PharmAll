import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/models/drug.dart';
import '../../../core/domain/models/user_profile.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/accessibility_app_bar.dart';
import '../../auth/presentation/damumed_auth_sheet.dart';
import '../../profile_accessibility/domain/accessibility_settings.dart';

/// Упрощённый режим «3 Кнопки» (для пожилых людей и людей с тремором рук):
/// Главный экран трансформируется в 3 гигантские карточки во весь экран:
/// 1. «Найти лекарство» (Голос / Фото рецепта / Текст).
/// 2. «Повторить прошлый заказ» (в 1 клик).
/// 3. «Помощь фармацевта / Позвать родственника».
class ThreeButtonsHomeScreen extends ConsumerWidget {
  const ThreeButtonsHomeScreen({
    super.key,
    required this.onOpenSearchWithMode,
  });

  /// Коллбэк открытия экрана поиска (опционально сразу с голосом или сканером рецепта).
  final void Function({bool openVoice, bool openOcr}) onOpenSearchWithMode;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(accessibilityProvider);
    final cart = ref.watch(cartProvider);
    final historyAsync = ref.watch(orderHistoryProvider);
    final profile = ref.watch(userProfileProvider);

    return Scaffold(
      appBar: const AccessibilityAppBar(
        title: 'Pharmall · Простой режим',
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useScroll = constraints.maxHeight < 680;
            final cards = [
              // КНОПКА 1: «Найти лекарство» (Голос / Фото рецепта / Текст)
              _GiantActionCard(
                number: '1',
                title: 'Найти лекарство',
                subtitle:
                    'Сказать голосом, сфотографировать рецепт врача или ввести текст',
                icon: Icons.mic_rounded,
                accentColor: const Color(0xFF005A4E),
                highContrast: settings.isHighContrast,
                onTap: () => _showFindMedicineModal(context),
              ),
              // КНОПКА 2: «Повторить прошлый заказ» (в 1 клик)
              _GiantActionCard(
                number: '2',
                title: 'Повторить прошлый заказ',
                subtitle:
                    'В 1 клик соберём ваши регулярные таблетки по лучшей цене дня',
                icon: Icons.replay_circle_filled_rounded,
                accentColor: const Color(0xFF0B6E99),
                highContrast: settings.isHighContrast,
                onTap: () => _repeatLastOrder(context, ref, historyAsync.value),
              ),
              // КНОПКА 3: «Помощь фармацевта / Позвать родственника»
              _GiantActionCard(
                number: '3',
                title: 'Помощь фармацевта /\nПозвать родственника',
                subtitle:
                    'Отправить корзину дочери (${profile.caregiver.name}) или позвонить дежурному провизору',
                icon: Icons.support_agent_rounded,
                accentColor: const Color(0xFF7B2CBF),
                highContrast: settings.isHighContrast,
                onTap: () => _showHelpOrCaregiverModal(context, ref, profile),
              ),
            ];

            final header = Semantics(
              container: true,
              label: 'Здравствуйте, ${profile.patient.name}. '
                  'На экране три крупные кнопки. Выберите нужное действие.',
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outline,
                    width: settings.isHighContrast ? 3 : 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.waving_hand_rounded, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => showDamumedAuthSheet(context),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Здравствуйте, ${profile.patient.name}!',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              profile.isAuthenticated
                                  ? '✓ Damumed / ИИН подключён (${profile.patient.clinicName})'
                                  : 'Нажмите, чтобы войти через Damumed или ИИН →',
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (cart.items.isNotEmpty)
                      FilledButton.icon(
                        onPressed: () => context.go('/cart'),
                        icon: const Icon(Icons.shopping_bag_rounded),
                        label: Text('Корзина (${cart.totalPacks})'),
                      ),
                  ],
                ),
              ),
            );

            if (useScroll) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                children: [
                  header,
                  const SizedBox(height: 14),
                  for (final card in cards) ...[
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 132),
                      child: card,
                    ),
                    const SizedBox(height: 14),
                  ],
                ],
              );
            }

            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  const SizedBox(height: 14),
                  Expanded(child: cards[0]),
                  const SizedBox(height: 14),
                  Expanded(child: cards[1]),
                  const SizedBox(height: 14),
                  Expanded(child: cards[2]),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  void _showFindMedicineModal(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Как вам удобнее найти лекарство?',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(72)),
              onPressed: () {
                Navigator.of(ctx).pop();
                onOpenSearchWithMode(openVoice: true, openOcr: false);
              },
              icon: const Icon(Icons.mic_rounded, size: 32),
              label: const Text(
                'Сказать голосом (микрофон)',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(72)),
              onPressed: () {
                Navigator.of(ctx).pop();
                onOpenSearchWithMode(openVoice: false, openOcr: true);
              },
              icon: const Icon(Icons.document_scanner_rounded, size: 32),
              label: const Text(
                'Сфотографировать рецепт или коробку',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(72)),
              onPressed: () {
                Navigator.of(ctx).pop();
                onOpenSearchWithMode(openVoice: false, openOcr: false);
              },
              icon: const Icon(Icons.keyboard_alt_outlined, size: 30),
              label: const Text(
                'Набрать название крупными буквами',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _repeatLastOrder(
    BuildContext context,
    WidgetRef ref,
    List<PastOrder>? orders,
  ) {
    final market = ref.read(marketProvider);
    final pastOrder = (orders != null && orders.isNotEmpty)
        ? orders.first
        : PastOrder(
            id: 'PH-240917',
            date: DateTime(2026, 9, 21),
            lines: const [
              PastOrderLine(drugId: 'd05', quantity: 1),
              PastOrderLine(drugId: 'd13', quantity: 1),
              PastOrderLine(drugId: 'd09', quantity: 1),
              PastOrderLine(drugId: 'd11', quantity: 1),
            ],
            total: 13980,
            pharmacyTitle: 'Биосфера, пр. Абая, 52',
          );

    ref.read(cartProvider.notifier).loadFromPastOrder(pastOrder);
    final names = pastOrder.lines
        .map((l) => market.drugById(l.drugId))
        .whereType<Drug>()
        .map((d) => d.displayName)
        .join(', ');

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 4),
        content: Text(
          'Прошлый заказ №${pastOrder.id} ($names) загружен в Умную корзину!',
        ),
      ),
    );
    context.go('/cart');
  }

  void _showHelpOrCaregiverModal(
    BuildContext context,
    WidgetRef ref,
    UserProfile profile,
  ) {
    final pricing = ref.read(activeOrderPricingProvider);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Помощь близких и фармацевта',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Text(
              'Ваш связанный опекун: ${profile.caregiver.title}, тел. ${profile.caregiver.phone}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(72)),
              onPressed: () {
                ref.read(caregiverRequestProvider.notifier).createFromCurrentCart();
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Корзина на сумму ${formatTenge(pricing.total)} отправлена опекуну '
                      '${profile.caregiver.name}! Переключаем на экран проверки опекуна.',
                    ),
                  ),
                );
                ref.read(accessibilityProvider.notifier).setRole(UserRole.caregiver);
                context.go('/caregiver');
              },
              icon: const Icon(Icons.send_to_mobile_rounded, size: 30),
              label: Text(
                'Отправить корзину родственнику (${profile.caregiver.name})',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(72)),
              onPressed: () {
                Navigator.of(ctx).pop();
                showDialog<void>(
                  context: context,
                  builder: (dCtx) => AlertDialog(
                    title: const Text('Связь с дежурным фармацевтом'),
                    content: const Text(
                      'Дежурный провизор Pharmall (г. Алматы) получил ваш запрос и перезвонит '
                      'в течение 1 минуты. Он поможет разобрать почерк врача в рецепте '
                      'и соберёт заказ по телефону.\n\n'
                      'Для слабослышащих клиентов доступен текстовый видеочат с сурдопереводом.',
                    ),
                    actions: [
                      FilledButton(
                        onPressed: () => Navigator.of(dCtx).pop(),
                        child: const Text('Понятно, жду звонка'),
                      ),
                    ],
                  ),
                );
              },
              icon: const Icon(Icons.phone_in_talk_rounded, size: 30),
              label: const Text(
                'Бесплатный звонок дежурному фармацевту',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GiantActionCard extends StatelessWidget {
  const _GiantActionCard({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.highContrast,
    required this.onTap,
  });

  final String number;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final bool highContrast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = highContrast ? scheme.surface : accentColor;
    final fg = highContrast ? scheme.onSurface : Colors.white;

    return Semantics(
      button: true,
      label: 'Кнопка $number. $title. $subtitle',
      excludeSemantics: true,
      child: Material(
        color: bg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(
            color: highContrast ? scheme.onSurface : accentColor,
            width: highContrast ? 4 : 2,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    color: highContrast
                        ? scheme.onSurface
                        : Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: 38,
                    color: highContrast ? scheme.surface : Colors.white,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$number. $title',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: fg,
                          height: 1.15,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: fg.withValues(alpha: 0.92),
                          height: 1.25,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.arrow_forward_ios_rounded, color: fg, size: 26),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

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
/// Главный экран трансформируется в 3 крупные карточки без лишних подсказок:
/// 1. «Найти лекарство».
/// 2. «Повторить прошлый заказ».
/// 3. «Помощь фармацевта или близких».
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
        title: 'Pharmall · 3 Кнопки',
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(1.0);
            final isCompactWidth = constraints.maxWidth < 380;
            final useScroll = constraints.maxHeight < 540 || textScale > 1.2;
            final stackHeader = constraints.maxWidth < 340 || textScale > 1.35;

            final cards = [
              // КНОПКА 1: «Найти лекарство»
              _GiantActionCard(
                number: '1',
                title: 'Найти лекарство',
                icon: Icons.search_rounded,
                accentColor: const Color(0xFF005A4E),
                highContrast: settings.isHighContrast,
                compact: isCompactWidth,
                onTap: () => _showFindMedicineModal(context),
              ),
              // КНОПКА 2: «Повторить прошлый заказ»
              _GiantActionCard(
                number: '2',
                title: 'Повторить прошлый заказ',
                icon: Icons.replay_circle_filled_rounded,
                accentColor: const Color(0xFF0B6E99),
                highContrast: settings.isHighContrast,
                compact: isCompactWidth,
                onTap: () => _repeatLastOrder(context, ref, historyAsync.value),
              ),
              // КНОПКА 3: «Помощь фармацевта или близких»
              _GiantActionCard(
                number: '3',
                title: 'Помощь фармацевта или близких',
                icon: Icons.support_agent_rounded,
                accentColor: const Color(0xFF7B2CBF),
                highContrast: settings.isHighContrast,
                compact: isCompactWidth,
                onTap: () => _showHelpOrCaregiverModal(context, ref, profile),
              ),
            ];

            final header = Semantics(
              container: true,
              label: 'Здравствуйте, ${profile.patient.name}. Выберите нужное действие.',
              child: Container(
                padding: EdgeInsets.symmetric(
                  horizontal: isCompactWidth ? 12 : 16,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outline,
                    width: settings.isHighContrast ? 3 : 1.5,
                  ),
                ),
                child: stackHeader
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => showDamumedAuthSheet(context),
                            child: Row(
                              children: [
                                Icon(
                                  profile.isAuthenticated
                                      ? Icons.verified_user_rounded
                                      : Icons.account_circle_rounded,
                                  size: 24,
                                  color: Theme.of(context).colorScheme.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    profile.patient.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: isCompactWidth ? 15 : 16,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (cart.items.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(44, 42),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                              onPressed: () => context.go('/cart'),
                              icon: const Icon(Icons.shopping_bag_rounded, size: 18),
                              label: Text(
                                'Корзина (${cart.totalPacks})',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ],
                      )
                    : Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => showDamumedAuthSheet(context),
                              child: Row(
                                children: [
                                  Icon(
                                    profile.isAuthenticated
                                        ? Icons.verified_user_rounded
                                        : Icons.account_circle_rounded,
                                    size: 24,
                                    color: Theme.of(context).colorScheme.primary,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      profile.patient.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: isCompactWidth ? 15 : 16,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (cart.items.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            FilledButton.tonalIcon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(44, 42),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                              ),
                              onPressed: () => context.go('/cart'),
                              icon: const Icon(Icons.shopping_bag_rounded, size: 18),
                              label: Text(
                                'Корзина (${cart.totalPacks})',
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            );

            if (useScroll) {
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                children: [
                  header,
                  const SizedBox(height: 12),
                  for (final card in cards) ...[
                    ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 112),
                      child: card,
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              );
            }

            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  const SizedBox(height: 12),
                  Expanded(child: cards[0]),
                  const SizedBox(height: 12),
                  Expanded(child: cards[1]),
                  const SizedBox(height: 12),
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
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Найти лекарство',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
              onPressed: () {
                Navigator.of(ctx).pop();
                onOpenSearchWithMode(openVoice: true, openOcr: false);
              },
              icon: const Icon(Icons.mic_rounded, size: 28),
              label: const Text(
                'Сказать голосом',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
              onPressed: () {
                Navigator.of(ctx).pop();
                onOpenSearchWithMode(openVoice: false, openOcr: true);
              },
              icon: const Icon(Icons.document_scanner_rounded, size: 28),
              label: const Text(
                'Сфотографировать рецепт',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(64)),
              onPressed: () {
                Navigator.of(ctx).pop();
                onOpenSearchWithMode(openVoice: false, openOcr: false);
              },
              icon: const Icon(Icons.keyboard_alt_outlined, size: 26),
              label: const Text(
                'Ввести название текстом',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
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
          'Прошлый заказ №${pastOrder.id} ($names) загружен в корзину!',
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
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Помощь фармацевта или близких',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(64)),
              onPressed: () {
                ref.read(caregiverRequestProvider.notifier).createFromCurrentCart();
                Navigator.of(ctx).pop();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      'Корзина на сумму ${formatTenge(pricing.total)} отправлена близкому '
                      '(${profile.caregiver.name}).',
                    ),
                  ),
                );
                ref.read(accessibilityProvider.notifier).setRole(UserRole.caregiver);
                context.go('/caregiver');
              },
              icon: const Icon(Icons.send_to_mobile_rounded, size: 26),
              label: Text(
                'Отправить близким (${profile.caregiver.name})',
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(64)),
              onPressed: () {
                Navigator.of(ctx).pop();
                showDialog<void>(
                  context: context,
                  builder: (dCtx) => AlertDialog(
                    title: const Text('Звонок фармацевту'),
                    content: const Text(
                      'Дежурный провизор Pharmall перезвонит вам в течение 1 минуты '
                      'и поможет собрать заказ по телефону.',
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
              icon: const Icon(Icons.phone_in_talk_rounded, size: 26),
              label: const Text(
                'Позвонить фармацевту',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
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
    required this.icon,
    required this.accentColor,
    required this.highContrast,
    required this.compact,
    required this.onTap,
  });

  final String number;
  final String title;
  final IconData icon;
  final Color accentColor;
  final bool highContrast;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = highContrast ? scheme.surface : accentColor;
    final fg = highContrast ? scheme.onSurface : Colors.white;

    return Semantics(
      button: true,
      label: 'Кнопка $number. $title',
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
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 16 : 20,
              vertical: compact ? 12 : 16,
            ),
            child: Row(
              children: [
                Container(
                  width: compact ? 58 : 66,
                  height: compact ? 58 : 66,
                  decoration: BoxDecoration(
                    color: highContrast
                        ? scheme.onSurface
                        : Colors.white.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    icon,
                    size: compact ? 32 : 36,
                    color: highContrast ? scheme.surface : Colors.white,
                  ),
                ),
                SizedBox(width: compact ? 14 : 16),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: compact ? 18 : 22,
                      fontWeight: FontWeight.w900,
                      color: fg,
                      height: 1.2,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: highContrast
                        ? scheme.onSurface.withValues(alpha: 0.12)
                        : Colors.white.withValues(alpha: 0.16),
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    color: fg,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/caregiver/presentation/caregiver_dashboard_screen.dart';
import '../../features/checkout/presentation/checkout_screen.dart';
import '../../features/profile_accessibility/presentation/accessibility_settings_screen.dart';
import '../../features/search/presentation/drug_detail_screen.dart';
import '../../features/search/presentation/search_screen.dart';
import '../../features/smart_cart/presentation/smart_cart_screen.dart';
import '../providers/app_providers.dart';
import '../services/tts_service.dart';
import '../widgets/accessibility_app_bar.dart';

/// Конфигурация `go_router` с поддержкой Deep Links (`pharmall://pharmall.kz/caregiver?items=...`)
/// и адаптивной нижней навигацией с крупными зонами нажатия (WCAG 2.1 Level AAA).
final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _MainShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const SearchScreen(),
                routes: [
                  GoRoute(
                    path: 'drug/:id',
                    builder: (context, state) => DrugDetailScreen(
                      drugId: state.pathParameters['id'] ?? 'd05',
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/cart',
                builder: (context, state) => const SmartCartScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/caregiver',
                builder: (context, state) => CaregiverDashboardScreen(
                  deepLinkItemsPayload: state.uri.queryParameters['items'],
                  deepLinkScenario: state.uri.queryParameters['sc'],
                ),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/accessibility',
                builder: (context, state) => const AccessibilitySettingsScreen(),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/checkout',
        builder: (context, state) => const CheckoutScreen(),
      ),
    ],
  );
});

class _MainShellScaffold extends ConsumerWidget {
  const _MainShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;
    final scheme = Theme.of(context).colorScheme;

    final textScale = MediaQuery.textScalerOf(context).scale(1.0);
    final navTextScale = textScale.clamp(0.85, 1.3);
    final navHeight = (78.0 * navTextScale.clamp(1.0, 1.3)).roundToDouble();
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 80;

    return Scaffold(
      body: Column(
        children: [
          const VoiceoverPlayerBar(),
          Expanded(child: navigationShell),
        ],
      ),
      bottomNavigationBar: keyboardOpen
          ? null
          : MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(navTextScale),
              ),
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    top: BorderSide(
                      color: isHc ? scheme.onSurface : scheme.outlineVariant,
                      width: isHc ? 3 : 1,
                    ),
                  ),
                ),
                child: NavigationBar(
                  height: navHeight,
                  selectedIndex: navigationShell.currentIndex,
          onDestinationSelected: (idx) {
            navigationShell.goBranch(
              idx,
              initialLocation: idx == navigationShell.currentIndex,
            );
            final tts = ref.read(ttsProvider);
            if (tts.autoReadPages) {
              final loc = switch (idx) {
                0 => '/',
                1 => '/cart',
                2 => '/caregiver',
                3 => '/accessibility',
                _ => '/',
              };
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (!context.mounted) return;
                final pageAudio = PageVoiceoverBuilder.buildForLocation(ref, loc);
                ref.read(ttsProvider.notifier).speak(
                      pageAudio.script,
                      title: pageAudio.title,
                    );
              });
            }
          },
          destinations: [
            NavigationDestination(
              icon: Icon(
                settings.isThreeButtons
                    ? Icons.view_agenda_outlined
                    : Icons.medication_outlined,
                size: 28,
              ),
              selectedIcon: Icon(
                settings.isThreeButtons
                    ? Icons.view_agenda_rounded
                    : Icons.medication_rounded,
                size: 30,
              ),
              label: settings.isThreeButtons ? '3 Кнопки' : 'Лекарства',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: cart.totalPacks > 0,
                label: Text('${cart.totalPacks}'),
                child: const Icon(Icons.shopping_cart_outlined, size: 28),
              ),
              selectedIcon: Badge(
                isLabelVisible: cart.totalPacks > 0,
                label: Text('${cart.totalPacks}'),
                child: const Icon(Icons.shopping_cart_rounded, size: 30),
              ),
              label: 'Корзина',
            ),
            const NavigationDestination(
              icon: Icon(Icons.family_restroom_outlined, size: 28),
              selectedIcon: Icon(Icons.family_restroom_rounded, size: 30),
              label: 'Близкие',
            ),
            const NavigationDestination(
              icon: Icon(Icons.accessibility_new_rounded, size: 28),
              selectedIcon: Icon(Icons.accessibility_new_rounded, size: 30),
              label: 'Удобство',
            ),
          ],
        ),
              ),
            ),
    );
  }
}

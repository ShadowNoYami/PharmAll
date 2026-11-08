import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/app_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/accessibility_app_bar.dart';
import '../../../core/widgets/accessible_drug_card.dart';
import '../../auth/presentation/damumed_auth_sheet.dart';
import 'three_buttons_home_screen.dart';
import 'voice_and_ocr_sheets.dart';

/// Главный экран поиска и выбора лекарств:
/// * Умная адаптивная верхняя панель: вверху страницы отображает полный интерфейс
///   (шапку, поиск, «Голосовой поиск», «Сканер рецепта» и категории), а при прокрутке
///   вниз плавно сворачивается (220 мс), оставляя закреплённым поле поиска.
/// * При прокрутке обратно вверх панель плавно раскрывается.
/// * Единый экземпляр `TextField` сохраняет текст, курсор, фокус и состояние клавиатуры.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _kHeaderAnimDuration = Duration(milliseconds: 220);

  late final TextEditingController _queryController;
  late final FocusNode _searchFocusNode;
  late final ScrollController _scrollController;
  late final AnimationController _collapseController;
  late final Animation<double> _collapseAnimation;

  bool _showCatalogInThreeButtonsMode = false;
  bool _isHeaderCollapsed = false;
  double _lastScrollPixels = 0.0;
  double _scrollDeltaAccumulator = 0.0;

  @override
  void initState() {
    super.initState();
    _queryController = TextEditingController(
      text: ref.read(searchFilterProvider).query,
    );
    _searchFocusNode = FocusNode();
    _scrollController = ScrollController();
    _collapseController = AnimationController(
      vsync: this,
      duration: _kHeaderAnimDuration,
    );
    _collapseAnimation = CurvedAnimation(
      parent: _collapseController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _queryController.dispose();
    _searchFocusNode.dispose();
    _scrollController.dispose();
    _collapseController.dispose();
    super.dispose();
  }

  void _setHeaderCollapsed(bool collapsed) {
    if (_isHeaderCollapsed == collapsed) return;
    _isHeaderCollapsed = collapsed;
    final disableAnimations =
        mounted && MediaQuery.disableAnimationsOf(context);
    if (disableAnimations) {
      _collapseController.value = collapsed ? 1.0 : 0.0;
    } else if (collapsed) {
      _collapseController.forward();
    } else {
      _collapseController.reverse();
    }
  }

  bool _onScrollNotification(ScrollNotification notification) {
    // Игнорируем горизонтальную прокрутку полосы категорий FilterChip.
    if (notification.metrics.axis != Axis.vertical) {
      return false;
    }

    final metrics = notification.metrics;

    // Если пользователь тянет список вниз в самом верху — раскрываем панель.
    if (notification is OverscrollNotification &&
        notification.overscroll < -6.0) {
      _scrollDeltaAccumulator = 0.0;
      _setHeaderCollapsed(false);
      return false;
    }

    if (notification is ScrollStartNotification) {
      _lastScrollPixels = metrics.pixels;
      _scrollDeltaAccumulator = 0.0;
      return false;
    }

    if (notification is ScrollUpdateNotification) {
      final currentPixels = metrics.pixels;
      final delta = currentPixels - _lastScrollPixels;
      _lastScrollPixels = currentPixels;

      // У самого верха страницы панель всегда плавно раскрывается.
      if (currentPixels <= 12.0 && _isHeaderCollapsed && delta < 0) {
        _scrollDeltaAccumulator = 0.0;
        _setHeaderCollapsed(false);
        return false;
      }

      // Игнорируем пружинящий overscroll за пределами контента.
      if (currentPixels < 0.0 || currentPixels > metrics.maxScrollExtent) {
        return false;
      }

      // Игнорируем синтетическую корректировку скролла во время анимации высоты шапки.
      if (_collapseController.isAnimating && notification.dragDetails == null) {
        return false;
      }

      // При смене направления движения пальца сбрасываем накопитель гистерезиса,
      // чтобы мелкие колебания пальца не переключали состояние панели.
      if ((delta > 0 && _scrollDeltaAccumulator < 0) ||
          (delta < 0 && _scrollDeltaAccumulator > 0)) {
        _scrollDeltaAccumulator = 0.0;
      }

      _scrollDeltaAccumulator += delta;

      final settings = ref.read(accessibilityProvider);
      final collapseThreshold = settings.tremorFilterEnabled ? 42.0 : 26.0;
      final expandThreshold = settings.tremorFilterEnabled ? 34.0 : 20.0;

      if (!_isHeaderCollapsed &&
          currentPixels > 24.0 &&
          metrics.maxScrollExtent > 140.0 &&
          _scrollDeltaAccumulator >= collapseThreshold) {
        _scrollDeltaAccumulator = 0.0;
        _setHeaderCollapsed(true);
      } else if (_isHeaderCollapsed &&
          _scrollDeltaAccumulator <= -expandThreshold) {
        _scrollDeltaAccumulator = 0.0;
        _setHeaderCollapsed(false);
      }
    }

    if (notification is ScrollEndNotification) {
      _scrollDeltaAccumulator = 0.0;
      if (metrics.pixels <= 8.0 && _isHeaderCollapsed) {
        _setHeaderCollapsed(false);
      }
    }

    return false;
  }

  Future<void> _openVoiceSearch() async {
    final recognized = await showVoiceSearchSheet(context);
    if (recognized != null && mounted) {
      _queryController.text = recognized;
      ref.read(searchFilterProvider.notifier).setQuery(recognized);
    }
  }

  Future<void> _openOcrScanner() async {
    await showOcrScannerSheet(context);
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(accessibilityProvider);

    // Если включён режим «3 Кнопки» и пользователь не открыл каталог,
    // отображаем полноэкранный интерфейс из 3 гигантских карточек.
    if (settings.isThreeButtons && !_showCatalogInThreeButtonsMode) {
      return ThreeButtonsHomeScreen(
        onOpenSearchWithMode: ({bool openVoice = false, bool openOcr = false}) {
          setState(() => _showCatalogInThreeButtonsMode = true);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (openVoice) {
              _openVoiceSearch();
            } else if (openOcr) {
              _openOcrScanner();
            }
          });
        },
      );
    }

    final filter = ref.watch(searchFilterProvider);
    final categories = ref.watch(drugCategoriesProvider);
    final results = ref.watch(searchResultsProvider);
    final cart = ref.watch(cartProvider);
    final pricing = ref.watch(activeOrderPricingProvider);
    final isHc = settings.isHighContrast;
    final minTarget = settings.minTouchTargetSize;
    final scheme = Theme.of(context).colorScheme;
    final isWideScreen = MediaQuery.sizeOf(context).width >= 480;

    final appBarWidget = AccessibilityAppBar(
      title: 'Pharmall · Аптеки',
      extraActions: [
        if (isWideScreen)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Semantics(
              button: true,
              label: 'Вход в аккаунт через Damumed или по ИИН',
              excludeSemantics: true,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(44, 46),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                ),
                onPressed: () => showDamumedAuthSheet(context),
                icon: const Icon(Icons.badge_rounded, size: 18),
                label: const Text(
                  'ИИН / Damumed',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 12.5),
                ),
              ),
            ),
          ),
        if (settings.isThreeButtons && _showCatalogInThreeButtonsMode)
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: IconButton.filledTonal(
              tooltip: 'Вернуться к 3 кнопкам',
              style: IconButton.styleFrom(
                minimumSize: const Size(40, 40),
              ),
              onPressed: () =>
                  setState(() => _showCatalogInThreeButtonsMode = false),
              icon: const Icon(Icons.view_agenda_rounded, size: 20),
            ),
          ),
      ],
    );

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1.0);
          final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 80;
          final isShortViewport =
              keyboardOpen || constraints.maxHeight < 580 || textScale > 1.35;
          final stackSearchButtons =
              constraints.maxWidth < 350 || textScale > 1.35;
          final btnVertPad = textScale > 1.35 ? 6.0 : 10.0;
          final effectiveMinTarget =
              textScale > 1.35 ? (minTarget - 6).clamp(44.0, 64.0) : minTarget;

          final voiceAndOcrButtons = stackSearchButtons
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      button: true,
                      label:
                          'Голосовой поиск лекарств. Произнесите название препарата или симптом вслух.',
                      excludeSemantics: true,
                      child: FilledButton.tonalIcon(
                        style: FilledButton.styleFrom(
                          minimumSize: Size.fromHeight(effectiveMinTarget),
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: btnVertPad,
                          ),
                        ),
                        onPressed: _openVoiceSearch,
                        icon: const Icon(Icons.mic_rounded, size: 22),
                        label: const Text(
                          'Голосовой поиск',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      button: true,
                      label:
                          'Сканер бумажного рецепта врача или упаковки таблеток по фото',
                      excludeSemantics: true,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          minimumSize: Size.fromHeight(effectiveMinTarget),
                          padding: EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: btnVertPad,
                          ),
                        ),
                        onPressed: _openOcrScanner,
                        icon: const Icon(
                          Icons.document_scanner_rounded,
                          size: 22,
                        ),
                        label: const Text(
                          'Сканер рецепта',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                )
              : Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        button: true,
                        label:
                            'Голосовой поиск лекарств. Произнесите название препарата или симптом вслух.',
                        excludeSemantics: true,
                        child: FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            minimumSize: Size.fromHeight(effectiveMinTarget),
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: btnVertPad,
                            ),
                          ),
                          onPressed: _openVoiceSearch,
                          icon: const Icon(Icons.mic_rounded, size: 22),
                          label: const Text(
                            'Голосовой поиск',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: settings.tremorFilterEnabled ? 12 : 8),
                    Expanded(
                      child: Semantics(
                        button: true,
                        label:
                            'Сканер бумажного рецепта врача или упаковки таблеток по фото',
                        excludeSemantics: true,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: Size.fromHeight(effectiveMinTarget),
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: btnVertPad,
                            ),
                          ),
                          onPressed: _openOcrScanner,
                          icon: const Icon(
                            Icons.document_scanner_rounded,
                            size: 22,
                          ),
                          label: const Text(
                            'Сканер рецепта',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ],
                );

          final categoryChipsBar = SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(
              horizontal: 16,
              vertical: textScale > 1.35 ? 4 : 8,
            ),
            child: Row(
              children: [
                FilterChip(
                  avatar: const Icon(Icons.apps_rounded, size: 18),
                  label: const Text('Все лекарства'),
                  selected: filter.category == null && !filter.onlyOtc,
                  onSelected: (_) =>
                      ref.read(searchFilterProvider.notifier).reset(),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  avatar: const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 18,
                  ),
                  label: const Text('Без рецепта'),
                  selected: filter.onlyOtc,
                  onSelected: (v) =>
                      ref.read(searchFilterProvider.notifier).toggleOnlyOtc(v),
                ),
                const SizedBox(width: 8),
                for (final cat in categories) ...[
                  FilterChip(
                    avatar: Icon(
                      AppTheme.categoryIcon(cat),
                      size: 18,
                      color: filter.category == cat
                          ? Colors.white
                          : (isHc
                              ? scheme.onSurface
                              : AppTheme.categoryColor(cat)),
                    ),
                    label: Text(AppTheme.shortCategoryLabel(cat)),
                    selected: filter.category == cat,
                    onSelected: (selected) => ref
                        .read(searchFilterProvider.notifier)
                        .setCategory(selected ? cat : null),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          );

          final cartSummaryBanner = Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            decoration: BoxDecoration(
              color: isHc ? scheme.surface : AppTheme.brandPrimary,
              borderRadius: isShortViewport ? BorderRadius.circular(16) : null,
              border: isHc
                  ? Border.all(color: scheme.onSurface, width: 3)
                  : null,
            ),
            child: LayoutBuilder(
              builder: (context, barConstraints) {
                final stackBar =
                    barConstraints.maxWidth < 340 || textScale > 1.35;
                final summaryInfo = Row(
                  children: [
                    Icon(
                      Icons.shopping_bag_rounded,
                      color: isHc ? scheme.onSurface : Colors.white,
                      size: 26,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'В корзине: ${packsLabel(cart.totalPacks)}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              color: isHc ? scheme.onSurface : Colors.white,
                            ),
                          ),
                          Text(
                            'Итого с доставкой: ${formatTenge(pricing.total)}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: isHc
                                  ? scheme.onSurface
                                  : Colors.white.withValues(alpha: 0.9),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
                final goCartBtn = FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: isHc ? scheme.onSurface : Colors.white,
                    foregroundColor:
                        isHc ? scheme.surface : AppTheme.brandPrimary,
                    minimumSize: const Size(120, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  onPressed: () => context.go('/cart'),
                  child: const Text(
                    'В корзину →',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                    ),
                  ),
                );
                if (stackBar) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      summaryInfo,
                      const SizedBox(height: 8),
                      goCartBtn,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: summaryInfo),
                    const SizedBox(width: 8),
                    goCartBtn,
                  ],
                );
              },
            ),
          );

          // При открытой клавиатуре на очень низком экране автоматически сворачиваем
          // дополнительные элементы шапки, оставляя закреплённым поле поиска.
          final forceCollapseForKeyboard =
              keyboardOpen && constraints.maxHeight < 520;
          final maxCollapsibleExtrasHeight =
              (constraints.maxHeight - 210.0).clamp(0.0, 420.0);

          return Column(
            children: [
              // Умная адаптивная верхняя панель с закреплённым полем поиска
              AnimatedBuilder(
                animation: _collapseAnimation,
                builder: (context, _) {
                  final progress = forceCollapseForKeyboard
                      ? 1.0
                      : _collapseAnimation.value.clamp(0.0, 1.0);
                  final visibilityFactor = (1.0 - progress).clamp(0.0, 1.0);
                  final isFullyCollapsed = progress >= 0.98;
                  final searchVerticalPad = lerpDouble(
                    isShortViewport ? 6.0 : 10.0,
                    8.0,
                    progress,
                  )!;

                  return Material(
                    color: scheme.surface,
                    child: SafeArea(
                      bottom: false,
                      child: Container(
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          boxShadow: progress > 0.05 && !isHc
                              ? [
                                  BoxShadow(
                                    color: Colors.black
                                        .withValues(alpha: 0.07 * progress),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ]
                              : null,
                          border: Border(
                            bottom: BorderSide(
                              color: Theme.of(context).dividerColor,
                              width: isHc ? 3 : 1,
                            ),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. Сворачиваемая верхняя шапка (заголовок и быстрые переключатели)
                            ClipRect(
                              child: Align(
                                alignment: Alignment.topCenter,
                                heightFactor: visibilityFactor,
                                child: Opacity(
                                  opacity: visibilityFactor,
                                  child: ExcludeSemantics(
                                    excluding: isFullyCollapsed,
                                    child: ExcludeFocus(
                                      excluding: isFullyCollapsed,
                                      child: MediaQuery.removePadding(
                                        context: context,
                                        removeTop: true,
                                        child: appBarWidget,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            // 2. Всегда закреплённое поле поиска (единый экземпляр TextField)
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                16,
                                searchVerticalPad,
                                16,
                                searchVerticalPad,
                              ),
                              child: Row(
                                children: [
                                  if (isFullyCollapsed &&
                                      settings.isThreeButtons &&
                                      _showCatalogInThreeButtonsMode)
                                    Padding(
                                      padding: const EdgeInsets.only(right: 8),
                                      child: IconButton.filledTonal(
                                        tooltip: 'Вернуться к 3 кнопкам',
                                        style: IconButton.styleFrom(
                                          minimumSize: const Size(44, 44),
                                        ),
                                        onPressed: () => setState(
                                          () => _showCatalogInThreeButtonsMode =
                                              false,
                                        ),
                                        icon: const Icon(
                                          Icons.view_agenda_rounded,
                                          size: 20,
                                        ),
                                      ),
                                    ),
                                  Expanded(
                                    child: Semantics(
                                      textField: true,
                                      label:
                                          'Поле поиска лекарств по названию или симптому (например: от давления, от головы, Конкор).',
                                      child: TextField(
                                        controller: _queryController,
                                        focusNode: _searchFocusNode,
                                        style: const TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                        ),
                                        textInputAction: TextInputAction.search,
                                        onChanged: (v) => ref
                                            .read(searchFilterProvider.notifier)
                                            .setQuery(v),
                                        decoration: InputDecoration(
                                          hintText:
                                              'Название или от чего (давление, боль, Конкор...)',
                                          prefixIcon: const Icon(
                                            Icons.search_rounded,
                                            size: 28,
                                          ),
                                          suffixIcon: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              if (filter.query.isNotEmpty)
                                                IconButton(
                                                  tooltip: 'Очистить поиск',
                                                  onPressed: () {
                                                    _queryController.clear();
                                                    ref
                                                        .read(
                                                          searchFilterProvider
                                                              .notifier,
                                                        )
                                                        .setQuery('');
                                                  },
                                                  icon: const Icon(
                                                    Icons.clear_rounded,
                                                  ),
                                                ),
                                              IconButton(
                                                tooltip:
                                                    'Голосовой ввод в строку поиска',
                                                onPressed: _openVoiceSearch,
                                                icon: const Icon(
                                                  Icons.mic_rounded,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // 3. Сворачиваемые дополнительные элементы (Голосовой поиск, Сканер рецепта и категории)
                            ClipRect(
                              child: Align(
                                alignment: Alignment.topCenter,
                                heightFactor: visibilityFactor,
                                child: Opacity(
                                  opacity: visibilityFactor,
                                  child: ExcludeSemantics(
                                    excluding: isFullyCollapsed,
                                    child: ExcludeFocus(
                                      excluding: isFullyCollapsed,
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          maxHeight: maxCollapsibleExtrasHeight,
                                        ),
                                        child: SingleChildScrollView(
                                          physics:
                                              const NeverScrollableScrollPhysics(),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              Padding(
                                                padding: EdgeInsets.fromLTRB(
                                                  16,
                                                  2,
                                                  16,
                                                  isShortViewport ? 4 : 6,
                                                ),
                                                child: voiceAndOcrButtons,
                                              ),
                                              categoryChipsBar,
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),

              // Подсказка, если сработала защита от опечаток
              if (filter.query.isNotEmpty &&
                  results.isNotEmpty &&
                  results.first.matchedByTypoCorrection)
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  color: isHc ? null : AppTheme.warningAmberSoft,
                  child: Text(
                    'Показаны подходящие лекарства: «${results.first.drug.tradeName} (${results.first.drug.inn})»',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),

              // Список понятных карточек лекарств
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScrollNotification,
                  child: results.isEmpty
                      ? SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.medication_liquid_rounded,
                                size: 56,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'Лекарство не найдено',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Попробуйте сказать название голосом, сфотографировать рецепт или сбросить фильтр.',
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 16),
                              FilledButton.icon(
                                onPressed: () {
                                  _queryController.clear();
                                  ref
                                      .read(searchFilterProvider.notifier)
                                      .reset();
                                  _setHeaderCollapsed(false);
                                },
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Показать все лекарства'),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                          itemCount: results.length + 1,
                          separatorBuilder: (_, _) => SizedBox(
                            height: settings.tremorFilterEnabled ? 18 : 14,
                          ),
                          itemBuilder: (context, index) {
                            if (index == 0) {
                              if (isShortViewport && cart.totalPacks > 0) {
                                return Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    const DamumedAccountBanner(compact: true),
                                    const SizedBox(height: 8),
                                    cartSummaryBanner,
                                  ],
                                );
                              }
                              return const DamumedAccountBanner(compact: true);
                            }
                            final hit = results[index - 1];
                            return AccessibleDrugCard(
                              drug: hit.drug,
                              matchedByInn: hit.matchedByInn,
                              matchedByTypo: hit.matchedByTypoCorrection,
                              onTapDetails: () =>
                                  context.go('/drug/${hit.drug.id}'),
                            );
                          },
                        ),
                ),
              ),

              // Наглядная нижняя плашка корзины, если в корзине уже есть лекарства
              if (cart.totalPacks > 0 && !keyboardOpen && !isShortViewport)
                cartSummaryBanner,
            ],
          );
        },
      ),
    );
  }
}

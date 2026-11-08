import 'dart:async';
import 'dart:math';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/caregiver/domain/caregiver_request.dart';
import '../../features/checkout/domain/checkout_models.dart';
import '../../features/profile_accessibility/domain/accessibility_settings.dart';
import '../../features/search/domain/search_models.dart';
import '../../features/smart_cart/domain/cart_item.dart';
import '../../features/smart_cart/domain/e_prescription_service.dart';
import '../../features/smart_cart/domain/generic_matcher.dart';
import '../../features/smart_cart/domain/order_pricing.dart';
import '../../features/smart_cart/domain/smart_cart_optimizer.dart';
import '../../features/smart_cart/domain/smart_cart_scenario.dart';
import '../constants/app_constants.dart';
import '../data/market_repository.dart';
import '../data/mock_api_client.dart';
import '../domain/models/drug.dart';
import '../domain/models/market_snapshot.dart';
import '../domain/models/user_profile.dart';
import '../utils/formatters.dart';

// ============================================================================
// 1. Инфраструктура и доступность (WCAG 2.1 Level AAA)
// ============================================================================

final mockApiClientProvider = Provider<MockApiClient>((ref) => MockApiClient());

final marketRepositoryProvider = Provider<MarketRepository>(
  (ref) => MarketRepository(ref.watch(mockApiClientProvider)),
);

final ePrescriptionServiceProvider = Provider<EPrescriptionService>(
  (ref) => EPrescriptionService(ref.watch(mockApiClientProvider)),
);

/// Озвучивание событий через системный экранный диктор (TalkBack / VoiceOver).
void announceForAccessibility(String message, {required bool enabled}) {
  if (!enabled) return;
  try {
    SemanticsService.announce(message, TextDirection.ltr);
  } catch (_) {
    // В headless-тестах биндинг семантики может быть не активен.
  }
}

class AccessibilityNotifier extends Notifier<AccessibilitySettings> {
  static const _kModeKey = 'a11y_mode';
  static const _kPaletteKey = 'a11y_palette';
  static const _kScaleKey = 'a11y_scale';
  static const _kTremorKey = 'a11y_tremor';
  static const _kVoiceKey = 'a11y_voice';
  static const _kRoleKey = 'a11y_role';

  @override
  AccessibilitySettings build() {
    _restoreFromPrefs();
    return const AccessibilitySettings();
  }

  Future<void> _restoreFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final mode = prefs.getString(_kModeKey);
      final palette = prefs.getString(_kPaletteKey);
      final scale = prefs.getDouble(_kScaleKey);
      final tremor = prefs.getBool(_kTremorKey);
      final voice = prefs.getBool(_kVoiceKey);
      final role = prefs.getString(_kRoleKey);
      if (mode == null &&
          palette == null &&
          scale == null &&
          tremor == null &&
          voice == null &&
          role == null) {
        return;
      }
      state = state.copyWith(
        mode: mode != null ? InterfaceMode.fromName(mode) : null,
        palette: palette != null ? HighContrastPalette.fromName(palette) : null,
        textScale: scale?.clamp(1.0, 2.0),
        tremorFilterEnabled: tremor,
        voiceAnnouncementsEnabled: voice,
        role: role != null ? UserRole.fromName(role) : null,
      );
    } catch (_) {}
  }

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kModeKey, state.mode.name);
      await prefs.setString(_kPaletteKey, state.palette.name);
      await prefs.setDouble(_kScaleKey, state.textScale);
      await prefs.setBool(_kTremorKey, state.tremorFilterEnabled);
      await prefs.setBool(_kVoiceKey, state.voiceAnnouncementsEnabled);
      await prefs.setString(_kRoleKey, state.role.name);
    } catch (_) {}
  }

  void setMode(InterfaceMode mode) {
    state = state.copyWith(mode: mode);
    _persist();
    announceForAccessibility(
      'Включён режим: ${mode.title}',
      enabled: state.voiceAnnouncementsEnabled,
    );
  }

  /// Быстрое циклическое переключение 3 режимов из AppBar.
  void cycleMode() {
    final next = switch (state.mode) {
      InterfaceMode.standard => InterfaceMode.highContrast,
      InterfaceMode.highContrast => InterfaceMode.threeButtons,
      InterfaceMode.threeButtons => InterfaceMode.standard,
    };
    setMode(next);
  }

  void setPalette(HighContrastPalette palette) {
    state = state.copyWith(palette: palette, mode: InterfaceMode.highContrast);
    _persist();
  }

  void setTextScale(double scale) {
    state = state.copyWith(textScale: scale.clamp(1.0, 2.0));
    _persist();
  }

  void toggleTremorFilter(bool value) {
    state = state.copyWith(tremorFilterEnabled: value);
    _persist();
  }

  void toggleVoiceAnnouncements(bool value) {
    state = state.copyWith(voiceAnnouncementsEnabled: value);
    _persist();
  }

  void setRole(UserRole role) {
    state = state.copyWith(role: role);
    _persist();
    announceForAccessibility(
      'Переключено на ${role.title}',
      enabled: state.voiceAnnouncementsEnabled,
    );
  }
}

final accessibilityProvider = NotifierProvider<AccessibilityNotifier, AccessibilitySettings>(
  AccessibilityNotifier.new,
);

// ============================================================================
// 2. Срез рынка и фоновая SLA-синхронизация остатков аптек (5–10 мин)
// ============================================================================

class MarketClockNotifier extends Notifier<DateTime> {
  @override
  DateTime build() => DateTime.now();

  void advance([Duration delta = const Duration(minutes: 1)]) {
    state = state.add(delta);
  }
}

final marketClockProvider = NotifierProvider<MarketClockNotifier, DateTime>(
  MarketClockNotifier.new,
);

class MarketNotifier extends Notifier<MarketSnapshot> {
  final _random = Random(77);
  Timer? _slaTimer;

  @override
  MarketSnapshot build() {
    final initialNow = ref.read(marketClockProvider);
    final snapshot = MarketRepository.buildSnapshot(initialNow);

    _slaTimer?.cancel();
    _slaTimer = Timer.periodic(AppConstants.stockSyncTick, (_) {
      ref.read(marketClockProvider.notifier).advance(const Duration(minutes: 1));
      final now = ref.read(marketClockProvider);
      state = MarketRepository.syncStock(state, now, _random);
    });
    ref.onDispose(() => _slaTimer?.cancel());

    return snapshot;
  }

  /// Принудительная синхронизация остатков со всеми онлайн-аптеками (SLA-пинг).
  Future<int> forceSyncAll() async {
    final api = ref.read(mockApiClientProvider);
    await api.call(() => true, minMs: 350, maxMs: 650);
    ref.read(marketClockProvider.notifier).advance(const Duration(minutes: 1));
    final now = ref.read(marketClockProvider);
    state = MarketRepository.syncStock(state, now, _random, force: true);
    return state.pharmacies.where((p) => p.hasLiveStock).length;
  }
}

final marketProvider = NotifierProvider<MarketNotifier, MarketSnapshot>(
  MarketNotifier.new,
);

class UserProfileNotifier extends Notifier<UserProfile> {
  @override
  UserProfile build() => MarketRepository.parseProfile();

  /// Вход через Damumed ID (полная медицинская карта пациента + поликлиника + ОСМС).
  void loginWithDamumed({
    required String name,
    required String iin,
    required String phone,
    required String address,
    required String clinicName,
    required String doctorName,
    required String osmsStatus,
    required String damumedId,
  }) {
    state = state.copyWith(
      isAuthenticated: true,
      authMethod: AuthMethodType.damumed,
      patient: state.patient.copyWith(
        name: name,
        iin: iin,
        phone: phone,
        address: address,
        clinicName: clinicName,
        doctorName: doctorName,
        osmsStatus: osmsStatus,
        damumedId: damumedId,
      ),
    );
    announceForAccessibility(
      'Выполнен вход через Damumed. Пациент: $name',
      enabled: ref.read(accessibilityProvider).voiceAnnouncementsEnabled,
    );
  }

  /// Вход по 12-значному ИИН Республики Казахстан (eGov / Damumed).
  void loginWithIin({
    required String iin,
    String? customName,
    String? customPhone,
    String? customAddress,
    String? clinicName,
  }) {
    final baseProfile = MarketRepository.parseProfile();
    final isDefaultPatient = iin == baseProfile.patient.iin;

    final resolvedName = (customName != null && customName.trim().isNotEmpty)
        ? customName.trim()
        : (isDefaultPatient
            ? baseProfile.patient.name
            : 'Пациент (ИИН ${iin.substring(0, 6)}...)');

    state = state.copyWith(
      isAuthenticated: true,
      authMethod: AuthMethodType.iinEgov,
      patient: state.patient.copyWith(
        name: resolvedName,
        iin: iin,
        phone: (customPhone != null && customPhone.trim().isNotEmpty)
            ? customPhone.trim()
            : baseProfile.patient.phone,
        address: (customAddress != null && customAddress.trim().isNotEmpty)
            ? customAddress.trim()
            : baseProfile.patient.address,
        clinicName: clinicName ?? 'Городская поликлиника №5, г. Алматы',
        doctorName: 'Ахметова Г. С., участковый терапевт',
        osmsStatus: 'Застрахован в системе ОСМС · Статус активен',
        damumedId: 'DM-KZ-${iin.substring(0, 6)}',
      ),
    );
    announceForAccessibility(
      'Выполнен вход по ИИН. Пациент: $resolvedName',
      enabled: ref.read(accessibilityProvider).voiceAnnouncementsEnabled,
    );
  }

  /// Выход в гостевой режим (для демонстрации повторного входа на презентации).
  void logoutToGuest() {
    state = state.copyWith(
      isAuthenticated: false,
      authMethod: AuthMethodType.guest,
    );
    announceForAccessibility(
      'Вы вышли из аккаунта Damumed',
      enabled: ref.read(accessibilityProvider).voiceAnnouncementsEnabled,
    );
  }
}

final userProfileProvider = NotifierProvider<UserProfileNotifier, UserProfile>(
  UserProfileNotifier.new,
);

final orderHistoryProvider = FutureProvider<List<PastOrder>>(
  (ref) => ref.watch(marketRepositoryProvider).fetchOrderHistory(),
);

// ============================================================================
// 3. Поиск и фильтрация каталога
// ============================================================================

class SearchFilterState {
  const SearchFilterState({
    this.query = '',
    this.category,
    this.onlyOtc = false,
  });

  final String query;
  final String? category;
  final bool onlyOtc;

  SearchFilterState copyWith({
    String? query,
    String? category,
    bool clearCategory = false,
    bool? onlyOtc,
  }) =>
      SearchFilterState(
        query: query ?? this.query,
        category: clearCategory ? null : (category ?? this.category),
        onlyOtc: onlyOtc ?? this.onlyOtc,
      );
}

class SearchFilterNotifier extends Notifier<SearchFilterState> {
  @override
  SearchFilterState build() => const SearchFilterState();

  void setQuery(String query) => state = state.copyWith(query: query);
  void setCategory(String? category) =>
      state = state.copyWith(category: category, clearCategory: category == null);
  void toggleOnlyOtc(bool value) => state = state.copyWith(onlyOtc: value);
  void reset() => state = const SearchFilterState();
}

final searchFilterProvider = NotifierProvider<SearchFilterNotifier, SearchFilterState>(
  SearchFilterNotifier.new,
);

final drugCategoriesProvider = Provider<List<String>>((ref) {
  final market = ref.watch(marketProvider);
  return market.drugs.map((d) => d.category).toSet().toList();
});

final searchResultsProvider = Provider<List<DrugSearchHit>>((ref) {
  final market = ref.watch(marketProvider);
  final filter = ref.watch(searchFilterProvider);
  return DrugSearchEngine.search(
    filter.query,
    market.drugs,
    categoryFilter: filter.category,
    onlyOtc: filter.onlyOtc,
  );
});

// ============================================================================
// 4. Корзина, замена на дженерики, Rx-проверка и алгоритм «Умная корзина»
// ============================================================================

class CartState {
  const CartState({
    required this.items,
    required this.selectedScenario,
    this.accumulatedGenericSavings = 0,
    this.genericUnitSavings = const {},
    this.verifiedIin,
  });

  final List<CartItem> items;
  final ScenarioType selectedScenario;

  /// Сумма, которую пользователь уже сэкономил, нажав «Заменить на аналог и сэкономить X ₸».
  final int accumulatedGenericSavings;

  /// Экономия на 1 упаковку по ID заменённого дженерика для точного пересчёта при изменении количества/удалении.
  final Map<String, int> genericUnitSavings;
  final String? verifiedIin;

  int get totalPacks => items.fold(0, (s, i) => s + i.quantity);
  bool get hasRxItems => items.any((i) => i.drug.isRx);
  bool get hasUnresolvedRx => items.any((i) => i.needsRxDecision);

  CartState copyWith({
    List<CartItem>? items,
    ScenarioType? selectedScenario,
    int? accumulatedGenericSavings,
    Map<String, int>? genericUnitSavings,
    String? verifiedIin,
  }) =>
      CartState(
        items: items ?? this.items,
        selectedScenario: selectedScenario ?? this.selectedScenario,
        accumulatedGenericSavings:
            accumulatedGenericSavings ?? this.accumulatedGenericSavings,
        genericUnitSavings: genericUnitSavings ?? this.genericUnitSavings,
        verifiedIin: verifiedIin ?? this.verifiedIin,
      );
}

class CartNotifier extends Notifier<CartState> {
  static const _kCartItemsKey = 'cart_items_v1';
  static const _kCartScenarioKey = 'cart_scenario_v1';

  @override
  CartState build() {
    // Предзаполненная демо-корзина (3 регулярных препарата пожилого человека:
    // Конкор 5 мг, Кардиомагнил 75 мг, Лозап 50 мг), чтобы «Умная корзина»
    // и все 3 сценария работали сразу после запуска приложения.
    final market = ref.read(marketProvider);
    final demoDrugs = ['d05', 'd13', 'd09']
        .map(market.drugById)
        .whereType<Drug>()
        .map(CartItem.create)
        .toList();

    _restoreCartFromPrefs();

    return CartState(
      items: demoDrugs,
      selectedScenario: ScenarioType.cheapest,
    );
  }

  int _recalculateGenericSavings(
    List<CartItem> items,
    Map<String, int> unitSavings,
  ) {
    var total = 0;
    for (final item in items) {
      final savingPerUnit = unitSavings[item.drug.id];
      if (savingPerUnit != null && savingPerUnit > 0) {
        total += savingPerUnit * item.quantity;
      }
    }
    return total;
  }

  Future<void> _restoreCartFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedPayload = prefs.getString(_kCartItemsKey);
      final savedScenario = prefs.getString(_kCartScenarioKey);
      if (savedPayload == null) return;
      if (savedPayload.isEmpty) {
        state = state.copyWith(
          items: const [],
          accumulatedGenericSavings: 0,
          genericUnitSavings: const {},
          selectedScenario: savedScenario != null
              ? ScenarioType.fromName(savedScenario)
              : state.selectedScenario,
        );
        return;
      }
      importFromDeepLinkPayload(
        savedPayload,
        scenario: savedScenario != null
            ? ScenarioType.fromName(savedScenario)
            : null,
        persistAfterImport: false,
      );
    } catch (_) {}
  }

  Future<void> _persistCart() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = state.items.map((item) {
        final rxCode = switch (item.rxStatus) {
          RxStatus.verified => 'v',
          RxStatus.reserved => 'r',
          RxStatus.pending => 'p',
          RxStatus.notRequired => 'n',
        };
        return '${item.drug.id}:${item.quantity}:$rxCode';
      }).join(',');
      await prefs.setString(_kCartItemsKey, payload);
      await prefs.setString(_kCartScenarioKey, state.selectedScenario.name);
    } catch (_) {}
  }

  void selectScenario(ScenarioType type) {
    state = state.copyWith(selectedScenario: type);
    _persistCart();
  }

  void addDrug(Drug drug, {int quantity = 1}) {
    final safeQty = quantity.clamp(1, 20);
    final idx = state.items.indexWhere((i) => i.drug.id == drug.id);
    final updated = [...state.items];
    if (idx >= 0) {
      final current = updated[idx];
      updated[idx] = current.copyWith(
        quantity: (current.quantity + safeQty).clamp(1, 20),
      );
    } else {
      updated.add(CartItem.create(drug, quantity: safeQty));
    }
    state = state.copyWith(
      items: updated,
      accumulatedGenericSavings:
          _recalculateGenericSavings(updated, state.genericUnitSavings),
    );
    _persistCart();
    announceForAccessibility(
      'Добавлено в корзину: ${drug.displayName}',
      enabled: ref.read(accessibilityProvider).voiceAnnouncementsEnabled,
    );
  }

  void setQuantity(String drugId, int quantity) {
    if (quantity <= 0) {
      removeDrug(drugId);
      return;
    }
    final safeQty = quantity.clamp(1, 20);
    final updated = [
      for (final item in state.items)
        if (item.drug.id == drugId) item.copyWith(quantity: safeQty) else item,
    ];
    state = state.copyWith(
      items: updated,
      accumulatedGenericSavings:
          _recalculateGenericSavings(updated, state.genericUnitSavings),
    );
    _persistCart();
  }

  void removeDrug(String drugId) {
    final updated = state.items.where((i) => i.drug.id != drugId).toList();
    final updatedUnitSavings = Map<String, int>.from(state.genericUnitSavings)
      ..remove(drugId);
    state = state.copyWith(
      items: updated,
      genericUnitSavings: updatedUnitSavings,
      accumulatedGenericSavings:
          _recalculateGenericSavings(updated, updatedUnitSavings),
    );
    _persistCart();
  }

  void clear() {
    state = state.copyWith(
      items: const [],
      accumulatedGenericSavings: 0,
      genericUnitSavings: const {},
    );
    _persistCart();
  }

  /// Замена препарата в корзине на сертифицированный аналог (дженерик) по МНН.
  void replaceWithGeneric(GenericMatch match) {
    final updated = <CartItem>[];
    for (final item in state.items) {
      if (item.drug.id == match.original.id) {
        final existingGenericIdx =
            updated.indexWhere((x) => x.drug.id == match.generic.id);
        if (existingGenericIdx >= 0) {
          final existing = updated[existingGenericIdx];
          updated[existingGenericIdx] = existing.copyWith(
            quantity: (existing.quantity + item.quantity).clamp(1, 20),
          );
        } else {
          updated.add(CartItem(
            drug: match.generic,
            quantity: item.quantity,
            rxStatus: item.rxStatus,
            ePrescriptionNumber: item.ePrescriptionNumber,
          ));
        }
      } else {
        updated.add(item);
      }
    }
    final updatedUnitSavings = <String, int>{
      ...state.genericUnitSavings,
      match.generic.id: match.unitSaving,
    };
    state = state.copyWith(
      items: updated,
      genericUnitSavings: updatedUnitSavings,
      accumulatedGenericSavings:
          _recalculateGenericSavings(updated, updatedUnitSavings),
    );
    _persistCart();
    announceForAccessibility(
      'Заменено на ${match.generic.displayName}. Экономия ${spokenTenge(match.totalSaving)}',
      enabled: ref.read(accessibilityProvider).voiceAnnouncementsEnabled,
    );
  }

  /// Повторить прошлый заказ в 1 клик.
  void loadFromPastOrder(PastOrder order) {
    final market = ref.read(marketProvider);
    final items = <CartItem>[];
    for (final line in order.lines) {
      final drug = market.drugById(line.drugId);
      if (drug != null) {
        items.add(CartItem.create(drug, quantity: line.quantity));
      }
    }
    state = CartState(
      items: items,
      selectedScenario: ScenarioType.cheapest,
    );
    _persistCart();
  }

  /// Загрузить препараты из распознанного рецепта (оригиналы или сразу выгодные аналоги).
  void addFromOcrScan(OcrScanResult scan, {required bool preferGenerics}) {
    for (final line in scan.recognizedLines) {
      final target =
          (preferGenerics && line.cheaperGeneric != null) ? line.cheaperGeneric! : line.matchedDrug;
      addDrug(target, quantity: line.detectedQuantity);
    }
  }

  /// Применить результаты проверки электронного рецепта по ИИН.
  void applyRxVerification(RxVerificationResult result) {
    final updated = state.items.map((item) {
      if (!item.drug.isRx) return item;
      final rx = result.matchedByDrugId[item.drug.id];
      if (rx != null) {
        return item.copyWith(
          rxStatus: RxStatus.verified,
          ePrescriptionNumber: rx.number,
        );
      }
      return item;
    }).toList();

    state = state.copyWith(items: updated, verifiedIin: result.iin);
  }

  /// Загрузить все препараты по активным электронным рецептам Damumed в корзину
  /// с автоматическим подтверждением рецепта (`RxStatus.verified`).
  int importFromDamumedPrescriptions({
    required String iin,
    required List<EPrescription> prescriptions,
    bool preferGenerics = false,
  }) {
    final market = ref.read(marketProvider);
    final updated = [...state.items];
    var affectedCount = 0;

    for (final rx in prescriptions) {
      final matchingDrugs = market.drugs.where((d) => rx.matchesDrug(d)).toList();
      if (matchingDrugs.isEmpty) continue;

      final Drug chosen = preferGenerics
          ? (matchingDrugs.where((d) => !d.isOriginal).firstOrNull ?? matchingDrugs.first)
          : (matchingDrugs.where((d) => d.isOriginal).firstOrNull ?? matchingDrugs.first);

      final existingIdx = updated.indexWhere((i) => i.drug.id == chosen.id);
      if (existingIdx >= 0) {
        updated[existingIdx] = updated[existingIdx].copyWith(
          rxStatus: RxStatus.verified,
          ePrescriptionNumber: rx.number,
        );
      } else {
        updated.add(
          CartItem(
            drug: chosen,
            quantity: 1,
            rxStatus: RxStatus.verified,
            ePrescriptionNumber: rx.number,
          ),
        );
      }
      affectedCount++;
    }

    state = state.copyWith(items: updated, verifiedIin: iin);
    return affectedCount;
  }

  /// Перевести рецептурную позицию в статус «Бронирование по фиксированной цене с выкупом в аптеке».
  void markRxAsReserved(String drugId) {
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.drug.id == drugId)
            item.copyWith(rxStatus: RxStatus.reserved, clearPrescription: true)
          else
            item,
      ],
    );
  }

  /// Перевести все неподтверждённые Rx-позиции в статус брони.
  void reserveAllPendingRx() {
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.needsRxDecision)
            item.copyWith(rxStatus: RxStatus.reserved, clearPrescription: true)
          else
            item,
      ],
    );
  }

  /// Восстановить корзину из Deep Link (для опекуна).
  void importFromDeepLinkPayload(
    String payload, {
    ScenarioType? scenario,
    bool persistAfterImport = true,
  }) {
    final market = ref.read(marketProvider);
    final parsed = <CartItem>[];
    for (final part in payload.split(',')) {
      final chunks = part.trim().split(':');
      if (chunks.isEmpty) continue;
      final drug = market.drugById(chunks[0]);
      if (drug == null) continue;
      final qty = (chunks.length > 1 ? (int.tryParse(chunks[1]) ?? 1) : 1).clamp(1, 20);
      final rxCode = chunks.length > 2 ? chunks[2] : (drug.isRx ? 'p' : 'n');
      final rxStatus = switch (rxCode) {
        'v' => RxStatus.verified,
        'r' => RxStatus.reserved,
        'p' => RxStatus.pending,
        _ => RxStatus.notRequired,
      };
      parsed.add(CartItem(
        drug: drug,
        quantity: qty,
        rxStatus: rxStatus,
        ePrescriptionNumber: rxStatus == RxStatus.verified ? 'ЭР-2026-0418833' : null,
      ));
    }
    if (parsed.isNotEmpty) {
      state = state.copyWith(
        items: parsed,
        selectedScenario: scenario ?? state.selectedScenario,
      );
      if (persistAfterImport) {
        _persistCart();
      }
    }
  }
}

final cartProvider = NotifierProvider<CartNotifier, CartState>(CartNotifier.new);

// ============================================================================
// 5. Подписка «Забота Плюс» и Семейный аккаунт («Пациент — Опекун»)
// ============================================================================

class CarePlusNotifier extends Notifier<CarePlusSubscription> {
  @override
  CarePlusSubscription build() => CarePlusSubscription(
        isActive: false,
        autoReorderEnabled: true,
        nextDeliveryDate: DateTime(2026, 11, 5),
        monthlySavedAmount: 2480,
        pillSchedule: const [
          PillScheduleEntry(
            id: 'p1',
            timeLabel: '08:30 · Утро',
            drugName: 'Конкор 5 мг',
            dosageInstruction: '1 таблетка утром до еды',
            takenToday: true,
          ),
          PillScheduleEntry(
            id: 'p2',
            timeLabel: '13:00 · День',
            drugName: 'Лозап 50 мг',
            dosageInstruction: '1 таблетка днём, запить водой',
            takenToday: true,
          ),
          PillScheduleEntry(
            id: 'p3',
            timeLabel: '20:00 · Вечер',
            drugName: 'Кардиомагнил 75 мг',
            dosageInstruction: '1 таблетка после ужина',
            takenToday: false,
          ),
        ],
      );

  void toggleSubscription(bool active) {
    state = state.copyWith(isActive: active);
    announceForAccessibility(
      active
          ? 'Подписка Забота Плюс подключена. Сервисный сбор и доставка теперь 0 тенге.'
          : 'Подписка Забота Плюс отключена.',
      enabled: ref.read(accessibilityProvider).voiceAnnouncementsEnabled,
    );
  }

  void toggleAutoReorder(bool enabled) {
    state = state.copyWith(autoReorderEnabled: enabled);
  }

  void togglePillTaken(String id) {
    state = state.copyWith(
      pillSchedule: [
        for (final entry in state.pillSchedule)
          if (entry.id == id) entry.copyWith(takenToday: !entry.takenToday) else entry,
      ],
    );
  }
}

final carePlusProvider = NotifierProvider<CarePlusNotifier, CarePlusSubscription>(
  CarePlusNotifier.new,
);

/// Расчёт всех 3 сценариев «Умной корзины» в реальном времени.
final smartCartResultProvider = Provider<SmartCartResult>((ref) {
  final cart = ref.watch(cartProvider);
  final market = ref.watch(marketProvider);
  final now = ref.watch(marketClockProvider);
  final carePlus = ref.watch(carePlusProvider);
  const optimizer = SmartCartOptimizer();

  return optimizer.optimize(
    items: cart.items,
    market: market,
    now: now,
    freeDelivery: carePlus.isActive,
  );
});

/// Активный выбранный сценарий (если выбранный недоступен — берётся `cheapest`).
final activeScenarioProvider = Provider<SmartCartScenario>((ref) {
  final cart = ref.watch(cartProvider);
  final result = ref.watch(smartCartResultProvider);
  final chosen = result[cart.selectedScenario];
  if (chosen.isAvailable) return chosen;
  return result[ScenarioType.cheapest];
});

/// Полная юнит-экономика текущего чека.
final activeOrderPricingProvider = Provider<OrderPricing>((ref) {
  final cart = ref.watch(cartProvider);
  final scenario = ref.watch(activeScenarioProvider);
  final carePlus = ref.watch(carePlusProvider);

  return OrderPricing.fromScenario(
    scenario,
    genericSavings: cart.accumulatedGenericSavings,
    carePlusActive: carePlus.isActive,
  );
});

/// Заявка опекуну (формируется при нажатии «Отправить на оплату родственнику»).
class CaregiverRequestNotifier extends Notifier<CaregiverRequest> {
  @override
  CaregiverRequest build() {
    final profile = ref.read(userProfileProvider);
    final cart = ref.read(cartProvider);
    return CaregiverRequest(
      id: 'REQ-8421',
      patientName: profile.patient.name,
      patientPhone: profile.patient.phone,
      patientAddress: profile.patient.address,
      createdAt: DateTime.now().subtract(const Duration(minutes: 12)),
      items: cart.items,
      selectedScenario: cart.selectedScenario,
      status: CaregiverRequestStatus.pendingReview,
      noteFromPatient: 'Доченька, проверь, пожалуйста, мои таблетки на месяц и оплати с Kaspi.',
      hasPrescriptionPhoto: true,
    );
  }

  /// Пациент отправляет текущую корзину опекуну.
  CaregiverRequest createFromCurrentCart({String? note, bool hasPhoto = true}) {
    final profile = ref.read(userProfileProvider);
    final cart = ref.read(cartProvider);
    final id = 'REQ-${1000 + DateTime.now().millisecond * 9}';
    final request = CaregiverRequest(
      id: id,
      patientName: profile.patient.name,
      patientPhone: profile.patient.phone,
      patientAddress: profile.patient.address,
      createdAt: DateTime.now(),
      items: cart.items,
      selectedScenario: cart.selectedScenario,
      status: CaregiverRequestStatus.pendingReview,
      noteFromPatient: note ??
          'Проверь, пожалуйста, совместимость и оплати собранную корзину в Pharmall.',
      hasPrescriptionPhoto: hasPhoto,
    );
    state = request;
    return request;
  }

  /// Опекун заменяет препарат в присланной корзине на сертифицированный аналог.
  void replaceItemWithGeneric(GenericMatch match) {
    ref.read(cartProvider.notifier).replaceWithGeneric(match);
    final updatedCart = ref.read(cartProvider);
    state = state.copyWith(items: updatedCart.items);
  }

  /// Опекун оплачивает присланную корзину в 1 клик.
  void markPaid(String paymentMethodTitle) {
    final updatedCart = ref.read(cartProvider);
    state = state.copyWith(
      items: updatedCart.items,
      status: CaregiverRequestStatus.paid,
      paidAt: DateTime.now(),
      paymentMethodTitle: paymentMethodTitle,
    );
    announceForAccessibility(
      'Корзина для ${state.patientName} успешно оплачена через $paymentMethodTitle',
      enabled: ref.read(accessibilityProvider).voiceAnnouncementsEnabled,
    );
  }
}

final caregiverRequestProvider =
    NotifierProvider<CaregiverRequestNotifier, CaregiverRequest>(
  CaregiverRequestNotifier.new,
);

// ============================================================================
// 6. Оформление заказа (Checkout) и инклюзивная доставка «В руки»
// ============================================================================

class InclusiveDeliveryNotifier extends Notifier<InclusiveDeliveryOptions> {
  @override
  InclusiveDeliveryOptions build() => const InclusiveDeliveryOptions(
        mobilityImpaired: true,
      );

  void toggleHearing(bool v) => state = state.copyWith(hearingImpaired: v);
  void toggleMobility(bool v) => state = state.copyWith(mobilityImpaired: v);
  void toggleVisually(bool v) => state = state.copyWith(visuallyImpaired: v);
  void setCustomNote(String note) => state = state.copyWith(customCourierNote: note);
}

final inclusiveDeliveryProvider =
    NotifierProvider<InclusiveDeliveryNotifier, InclusiveDeliveryOptions>(
  InclusiveDeliveryNotifier.new,
);

class SelectedPaymentMethodNotifier extends Notifier<PaymentMethodType> {
  @override
  PaymentMethodType build() => PaymentMethodType.uponReceipt;

  void select(PaymentMethodType method) => state = method;
}

final selectedPaymentMethodProvider =
    NotifierProvider<SelectedPaymentMethodNotifier, PaymentMethodType>(
  SelectedPaymentMethodNotifier.new,
);

class LastCompletedOrderNotifier extends Notifier<CompletedOrder?> {
  @override
  CompletedOrder? build() => null;

  void setOrder(CompletedOrder? order) => state = order;

  void clear() => state = null;
}

final lastCompletedOrderProvider =
    NotifierProvider<LastCompletedOrderNotifier, CompletedOrder?>(
  LastCompletedOrderNotifier.new,
);

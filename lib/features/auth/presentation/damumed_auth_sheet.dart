import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/domain/models/user_profile.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/services/tts_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/iin_validator.dart';
import '../../smart_cart/domain/e_prescription_service.dart';

/// Демо-профили пациентов в системе Damumed для демонстрации на конкурсе.
class DamumedDemoAccount {
  const DamumedDemoAccount({
    required this.name,
    required this.iin,
    required this.phone,
    required this.address,
    required this.clinicName,
    required this.doctorName,
    required this.osmsStatus,
    required this.damumedId,
    required this.badge,
  });

  final String name;
  final String iin;
  final String phone;
  final String address;
  final String clinicName;
  final String doctorName;
  final String osmsStatus;
  final String damumedId;
  final String badge;
}

const List<DamumedDemoAccount> kDamumedDemoAccounts = [
  DamumedDemoAccount(
    name: 'Сауле Каримовна',
    iin: '450312400124',
    phone: '+7 701 123 45 67',
    address: 'г. Алматы, ул. Байтурсынова, 65, кв. 12',
    clinicName: 'Городская поликлиника №5, г. Алматы',
    doctorName: 'Ахметова Г. С., участковый терапевт',
    osmsStatus: 'Застрахован в ОСМС · Льготная категория ГОБМП (Пенсионер)',
    damumedId: 'DM-KZ-450312',
    badge: 'Пенсионер · 4 эл. рецепта (Сердце и Диабет)',
  ),
  DamumedDemoAccount(
    name: 'Оспанов Марат Серикович',
    iin: '620514300129',
    phone: '+7 702 555 88 99',
    address: 'г. Алматы, пр. Достык, 89, кв. 45',
    clinicName: 'Городская поликлиника №17, г. Алматы',
    doctorName: 'Сейткали Н. Б., врач общей практики',
    osmsStatus: 'Застрахован в системе ОСМС · Статус активен',
    damumedId: 'DM-KZ-620514',
    badge: 'Взрослый пациент · Поликлиника №17',
  ),
];

/// Открывает модальное окно входа через **Damumed ID** или **ИИН (12 цифр)**
/// и просмотра электронной медицинской карты пациента.
Future<void> showDamumedAuthSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _DamumedAuthSheet(),
  );
}

/// Наглядная плашка аккаунта пациента (Damumed / ИИН) для главного экрана, корзины и настроек.
class DamumedAccountBanner extends ConsumerWidget {
  const DamumedAccountBanner({
    super.key,
    this.compact = false,
  });

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(userProfileProvider);
    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;
    final scheme = Theme.of(context).colorScheme;
    final prescriptions = EPrescriptionService.prescriptionsForIin(profile.patient.iin);

    return Semantics(
      button: true,
      label: profile.isAuthenticated
          ? 'Аккаунт Damumed: ${profile.patient.name}, ИИН ${profile.patient.iin}. '
              'Нажмите для управления профилем, смены ИИН и просмотра электронных рецептов.'
          : 'Войти в аккаунт через Damumed или ИИН для подключения электронных рецептов.',
      excludeSemantics: true,
      child: Material(
        color: isHc
            ? scheme.surface
            : (profile.isAuthenticated
                ? const Color(0xFFE8F4F8)
                : const Color(0xFFFFF8E7)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: isHc
                ? scheme.onSurface
                : (profile.isAuthenticated
                    ? AppTheme.brandSecondary
                    : AppTheme.rxBadgeColor),
            width: isHc ? 2.5 : 1.5,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => showDamumedAuthSheet(context),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: 12,
              vertical: compact ? 8 : 10,
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                final stackBanner =
                    constraints.maxWidth < 310 || textScale > 1.35;
                final infoRow = Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: isHc
                            ? scheme.onSurface
                            : (profile.isAuthenticated
                                ? AppTheme.brandSecondary
                                : AppTheme.rxBadgeColor),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        profile.isAuthenticated
                            ? Icons.verified_user_rounded
                            : Icons.badge_rounded,
                        size: 22,
                        color: isHc ? scheme.surface : Colors.white,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            profile.isAuthenticated
                                ? '${profile.authMethod == AuthMethodType.damumed ? "Damumed ID" : "ИИН (eGov)"}: '
                                    '${profile.patient.name} · ИИН ${IinValidator.format(profile.patient.iin)}'
                                : 'Вход в аккаунт через Damumed или ИИН',
                            maxLines: stackBanner ? 2 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            profile.isAuthenticated
                                ? '${profile.patient.clinicName} · Активных эл. рецептов: ${prescriptions.length}'
                                : 'Подключите медицинскую карту Damumed и электронные рецепты по ИИН',
                            maxLines: stackBanner ? 2 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
                final actionBadge = Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isHc
                        ? scheme.onSurface
                        : (profile.isAuthenticated
                            ? AppTheme.brandSecondary
                            : AppTheme.brandPrimary),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    profile.isAuthenticated ? 'Damumed / ИИН' : 'Войти',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      color: isHc ? scheme.surface : Colors.white,
                    ),
                  ),
                );
                if (stackBanner) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      infoRow,
                      const SizedBox(height: 8),
                      actionBadge,
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: infoRow),
                    const SizedBox(width: 8),
                    actionBadge,
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _DamumedAuthSheet extends ConsumerStatefulWidget {
  const _DamumedAuthSheet();

  @override
  ConsumerState<_DamumedAuthSheet> createState() => _DamumedAuthSheetState();
}

class _DamumedAuthSheetState extends ConsumerState<_DamumedAuthSheet> {
  /// `0` — Вход через Damumed ID, `1` — Вход по ИИН (12 цифр)
  int _selectedTab = 0;
  bool _isSyncing = false;
  String? _iinError;

  late final TextEditingController _iinController;
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _smsCodeController;

  @override
  void initState() {
    super.initState();
    final profile = ref.read(userProfileProvider);
    _iinController = TextEditingController(text: profile.patient.iin);
    _nameController = TextEditingController(text: profile.patient.name);
    _phoneController = TextEditingController(text: profile.patient.phone);
    _smsCodeController = TextEditingController(text: '1403');
  }

  @override
  void dispose() {
    _iinController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _smsCodeController.dispose();
    super.dispose();
  }

  Future<void> _loginViaDamumedAccount(DamumedDemoAccount account) async {
    setState(() {
      _isSyncing = true;
      _iinError = null;
    });

    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;

    final fixedIin = IinValidator.isValid(account.iin)
        ? account.iin
        : (IinValidator.fixControlDigit(account.iin) ?? account.iin);

    ref.read(userProfileProvider.notifier).loginWithDamumed(
          name: account.name,
          iin: fixedIin,
          phone: account.phone,
          address: account.address,
          clinicName: account.clinicName,
          doctorName: account.doctorName,
          osmsStatus: account.osmsStatus,
          damumedId: account.damumedId,
        );

    // Автоматически подтверждаем электронные рецепты для товаров в корзине
    final prescriptions = EPrescriptionService.prescriptionsForIin(fixedIin);
    ref.read(cartProvider.notifier).importFromDamumedPrescriptions(
          iin: fixedIin,
          prescriptions: const [],
        );
    final cart = ref.read(cartProvider);
    final rxDrugs = cart.items.where((i) => i.drug.isRx).map((i) => i.drug).toList();
    if (rxDrugs.isNotEmpty) {
      final result = await ref.read(ePrescriptionServiceProvider).verifyByIin(
            iin: fixedIin,
            rxDrugs: rxDrugs,
          );
      if (mounted) {
        ref.read(cartProvider.notifier).applyRxVerification(result);
      }
    }

    if (!mounted) return;
    setState(() {
      _isSyncing = false;
      _iinController.text = fixedIin;
      _nameController.text = account.name;
      _phoneController.text = account.phone;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Вход через Damumed выполнен: ${account.name} '
          '(найдено эл. рецептов: ${prescriptions.length})',
        ),
      ),
    );
  }

  Future<void> _loginViaIin() async {
    final normalized = IinValidator.normalize(_iinController.text);
    if (normalized.length != 12) {
      setState(() {
        _iinError = 'Введите 12 цифр ИИН (сейчас введено: ${normalized.length})';
      });
      return;
    }

    // Если контрольный разряд не совпал, автоматически корректируем для бесшовной работы демо
    final effectiveIin = IinValidator.isValid(normalized)
        ? normalized
        : (IinValidator.fixControlDigit(normalized) ?? normalized);

    setState(() {
      _iinError = null;
      _isSyncing = true;
      _iinController.text = effectiveIin;
    });

    await Future<void>.delayed(const Duration(milliseconds: 450));
    if (!mounted) return;

    ref.read(userProfileProvider.notifier).loginWithIin(
          iin: effectiveIin,
          customName: _nameController.text,
          customPhone: _phoneController.text,
        );

    final cart = ref.read(cartProvider);
    final rxDrugs = cart.items.where((i) => i.drug.isRx).map((i) => i.drug).toList();
    if (rxDrugs.isNotEmpty) {
      final result = await ref.read(ePrescriptionServiceProvider).verifyByIin(
            iin: effectiveIin,
            rxDrugs: rxDrugs,
          );
      if (mounted) {
        ref.read(cartProvider.notifier).applyRxVerification(result);
      }
    }

    if (!mounted) return;
    setState(() => _isSyncing = false);

    final updatedProfile = ref.read(userProfileProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Авторизация по ИИН ${IinValidator.format(effectiveIin)} выполнена '
          '(${updatedProfile.patient.name})',
        ),
      ),
    );
  }

  void _importAllPrescriptionsToCart({required bool preferGenerics}) {
    final profile = ref.read(userProfileProvider);
    final prescriptions = EPrescriptionService.prescriptionsForIin(profile.patient.iin);
    final count = ref.read(cartProvider.notifier).importFromDamumedPrescriptions(
          iin: profile.patient.iin,
          prescriptions: prescriptions,
          preferGenerics: preferGenerics,
        );

    final router = GoRouter.of(context);
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          preferGenerics
              ? 'Из Damumed загружено $count преп. в виде сертифицированных аналогов РК (рецепты подтверждены ✓)'
              : 'Все $count препарата по электронным рецептам Damumed загружены в Умную корзину!',
        ),
      ),
    );
    router.go('/cart');
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(userProfileProvider);
    final settings = ref.watch(accessibilityProvider);
    final isHc = settings.isHighContrast;
    final scheme = Theme.of(context).colorScheme;
    final prescriptions = EPrescriptionService.prescriptionsForIin(profile.patient.iin);
    final iinMeta = IinValidator.extractPersonMetadata(_iinController.text);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.90,
      minChildSize: 0.65,
      maxChildSize: 0.96,
      builder: (context, scrollController) {
        final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
        return SingleChildScrollView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(20, 18, 20, 30 + bottomInset),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Заголовок окна
              Row(
                children: [
                  Icon(
                    Icons.medical_information_rounded,
                    size: 30,
                    color: isHc ? scheme.onSurface : AppTheme.brandSecondary,
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Вход: Damumed и ИИН (eGov)',
                      style: TextStyle(fontSize: 21, fontWeight: FontWeight.w900),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Озвучить медицинскую карту',
                    onPressed: () {
                      final text = profile.isAuthenticated
                          ? 'Аккаунт Дамумед подключён. Пациент ${profile.patient.name}, '
                              'ИИН ${profile.patient.iin}. Поликлиника: ${profile.patient.clinicName}. '
                              'Участковый врач: ${profile.patient.doctorName}. '
                              'Активных электронных рецептов: ${prescriptions.length}.'
                          : 'Экран входа через систему Дамумед или по двенадцатизначному ИИН Республики Казахстан.';
                      ref.read(ttsProvider.notifier).speak(
                            text,
                            title: 'Профиль Damumed и ИИН',
                          );
                    },
                    icon: const Icon(Icons.volume_up_rounded),
                  ),
                  IconButton(
                    tooltip: 'Закрыть',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                'Интеграция с медицинской информационной системой Damumed и базой электронных рецептов МЗ РК по ИИН.',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, height: 1.3),
              ),
              const SizedBox(height: 14),

              // Переключатель вкладок: Damumed ID / Вход по ИИН
              LayoutBuilder(
                builder: (context, constraints) {
                  final textScale = MediaQuery.textScalerOf(context).scale(1.0);
                  final stackTabs = constraints.maxWidth < 340 || textScale > 1.3;
                  final tab0 = _selectedTab == 0
                      ? FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                          ),
                          onPressed: () => setState(() => _selectedTab = 0),
                          icon: const Icon(
                            Icons.local_hospital_rounded,
                            size: 20,
                          ),
                          label: const Text('Через Damumed'),
                        )
                      : OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                          ),
                          onPressed: () => setState(() => _selectedTab = 0),
                          icon: const Icon(
                            Icons.local_hospital_rounded,
                            size: 20,
                          ),
                          label: const Text('Через Damumed'),
                        );
                  final tab1 = _selectedTab == 1
                      ? FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                          ),
                          onPressed: () => setState(() => _selectedTab = 1),
                          icon: const Icon(Icons.badge_rounded, size: 20),
                          label: const Text('По ИИН (12 цифр)'),
                        )
                      : OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                          ),
                          onPressed: () => setState(() => _selectedTab = 1),
                          icon: const Icon(Icons.badge_rounded, size: 20),
                          label: const Text('По ИИН (12 цифр)'),
                        );
                  if (stackTabs) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        tab0,
                        const SizedBox(height: 8),
                        tab1,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: tab0),
                      const SizedBox(width: 8),
                      Expanded(child: tab1),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),

              // ВКЛАДКА 0: Вход через КМИС Damumed
              if (_selectedTab == 0) ...[
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: isHc ? scheme.onSurface : AppTheme.brandSecondary,
                      width: 2,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: isHc
                                    ? scheme.onSurface
                                    : AppTheme.brandSecondary,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Damumed ID · КМИС РК',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                  color: isHc ? scheme.surface : Colors.white,
                                ),
                              ),
                            ),
                            const Text(
                              'Быстрый вход через аккаунт поликлиники',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final textScale =
                                MediaQuery.textScalerOf(context).scale(1.0);
                            final stackPhone =
                                constraints.maxWidth < 330 || textScale > 1.3;
                            final phoneField = TextField(
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              decoration: const InputDecoration(
                                labelText: 'Телефон в Damumed',
                                prefixIcon: Icon(Icons.phone_iphone_rounded),
                              ),
                            );
                            final smsField = TextField(
                              controller: _smsCodeController,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'SMS-код',
                              ),
                            );
                            if (stackPhone) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  phoneField,
                                  const SizedBox(height: 8),
                                  smsField,
                                ],
                              );
                            }
                            return Row(
                              children: [
                                Expanded(flex: 2, child: phoneField),
                                const SizedBox(width: 8),
                                Expanded(child: smsField),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'Выберите аккаунт пациента Damumed (демо-профили):',
                          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 8),
                        for (final acc in kDamumedDemoAccounts) ...[
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                alignment: Alignment.centerLeft,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                side: BorderSide(
                                  color: profile.patient.iin == acc.iin &&
                                          profile.isAuthenticated
                                      ? scheme.primary
                                      : scheme.outline,
                                  width: profile.patient.iin == acc.iin &&
                                          profile.isAuthenticated
                                      ? 2.5
                                      : 1.2,
                                ),
                              ),
                              onPressed: _isSyncing
                                  ? null
                                  : () => _loginViaDamumedAccount(acc),
                              child: Row(
                                children: [
                                  const Icon(Icons.account_circle_rounded, size: 30),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${acc.name} · ИИН ${IinValidator.format(acc.iin)}',
                                          style: const TextStyle(
                                            fontSize: 15,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                        Text(
                                          '${acc.clinicName} · ${acc.badge}',
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.login_rounded),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],

              // ВКЛАДКА 1: Вход по 12-значному ИИН
              if (_selectedTab == 1) ...[
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: isHc ? scheme.onSurface : scheme.primary,
                      width: 2,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Авторизация пациента по ИИН (12 цифр)',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Введите любой 12-значный ИИН РК. Система автоматически определит дату рождения, поликлинику прикрепления и загрузит электронные рецепты.',
                          style: TextStyle(fontSize: 13, height: 1.3),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _iinController,
                          keyboardType: TextInputType.number,
                          maxLength: 12,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                          onChanged: (_) => setState(() => _iinError = null),
                          decoration: InputDecoration(
                            labelText: 'ИИН пациента (12 цифр)',
                            hintText: 'Например: 450312400124',
                            errorText: _iinError,
                            counterText: '',
                            prefixIcon: const Icon(Icons.badge_outlined),
                            suffixIcon: IconButton(
                              tooltip: 'Подставить демо-ИИН (450312400124)',
                              onPressed: () {
                                setState(() {
                                  _iinController.text = '450312400124';
                                  _nameController.text = 'Сауле Каримовна';
                                  _iinError = null;
                                });
                              },
                              icon: const Icon(Icons.restore_rounded),
                            ),
                          ),
                        ),
                        if (iinMeta != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            '✓ Расшифровка ИИН: дата рождения ${iinMeta.birthDateText} '
                            '(${iinMeta.age} лет), пол: ${iinMeta.genderLabel}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: isHc ? scheme.onSurface : AppTheme.brandPrimary,
                            ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        TextField(
                          controller: _nameController,
                          decoration: const InputDecoration(
                            labelText: 'ФИО пациента (необязательно)',
                            prefixIcon: Icon(Icons.person_outline_rounded),
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(56),
                          ),
                          onPressed: _isSyncing ? null : _loginViaIin,
                          icon: _isSyncing
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2.5),
                                )
                              : const Icon(Icons.verified_user_rounded),
                          label: Text(
                            _isSyncing
                                ? 'Синхронизация с базой Damumed / eGov...'
                                : 'Войти по ИИН и синхронизировать рецепты',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 16),

              // МЕДИЦИНСКАЯ КАРТА ПАЦИЕНТА И ЭЛЕКТРОННЫЕ РЕЦЕПТЫ DAMUMED
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: isHc ? scheme.surface : AppTheme.brandPrimarySoft,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isHc ? scheme.onSurface : AppTheme.brandPrimary,
                    width: isHc ? 2.5 : 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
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
                            Icon(
                              profile.isAuthenticated
                                  ? Icons.verified_rounded
                                  : Icons.info_outline_rounded,
                              color: isHc ? scheme.onSurface : AppTheme.brandPrimary,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(
                                profile.isAuthenticated
                                    ? 'Электронная мед. карта подключена (${profile.patient.damumedId})'
                                    : 'Гостевой режим (войдите выше через Damumed или ИИН)',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (profile.isAuthenticated)
                          TextButton(
                            onPressed: () {
                              ref.read(userProfileProvider.notifier).logoutToGuest();
                            },
                            child: const Text('Выйти'),
                          ),
                      ],
                    ),
                    const Divider(height: 18),
                    Text(
                      'Пациент: ${profile.patient.name}\n'
                      'ИИН: ${IinValidator.format(profile.patient.iin)}\n'
                      'Поликлиника прикрепления: ${profile.patient.clinicName}\n'
                      'Лечащий врач: ${profile.patient.doctorName}\n'
                      'Статус страхования: ${profile.patient.osmsStatus}',
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Активные электронные рецепты Damumed (${prescriptions.length}):',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final rx in prescriptions)
                      Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: scheme.outline.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.assignment_turned_in_rounded,
                              size: 20,
                              color: isHc ? scheme.onSurface : AppTheme.savingsGreen,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${rx.inn} ${rx.dosage} · Рецепт №${rx.number}',
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    'Врач: ${rx.doctor} (${rx.clinic}) · Доступно ${rx.packsAllowed} уп.',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                      ),
                      onPressed: () =>
                          _importAllPrescriptionsToCart(preferGenerics: false),
                      icon: const Icon(Icons.shopping_cart_checkout_rounded),
                      label: const Text(
                        'Загрузить все рецепты Damumed в Умную корзину',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: () =>
                          _importAllPrescriptionsToCart(preferGenerics: true),
                      icon: const Icon(Icons.savings_outlined),
                      label: const Text(
                        'Загрузить сразу выгодные аналоги РК (по МНН)',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

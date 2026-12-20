<div align="center">

# PharmAll

**Cross-platform Flutter pharmacy app with OCR/DataMatrix scanner, voice input, and adaptive search UI.**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-%5E3.9.2-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Riverpod](https://img.shields.io/badge/State-Riverpod%203.3-006B5B)](https://riverpod.dev)
[![GoRouter](https://img.shields.io/badge/Routing-go__router%2017.2-0A6894)](https://pub.dev/packages/go_router)
[![Accessibility](https://img.shields.io/badge/Accessibility-WCAG%202.1%20AAA-0F7B43)](https://www.w3.org/WAI/WCAG21/quickref/)
[![Version](https://img.shields.io/badge/Version-1.0.0%2B1-10201D)](pubspec.yaml)

**MVP for the Bolashak startup competition** · Demo market: Almaty, Kazakhstan (`₸`)

**[English](#en)** · **[Русский](#ru)**

</div>

---

<a id="en"></a>

# English

## Table of Contents

- [About](#en-about)
- [Screenshots](#en-screenshots)
- [Key Features](#en-features)
- [Smart Adaptive Search Header](#en-adaptive-search)
- [Accessibility & Universal Design](#en-accessibility)
- [Screens & Routes](#en-routes)
- [Tech Stack](#en-tech-stack)
- [Project Architecture](#en-architecture)
- [Business Logic & MVP Constants](#en-economics)
- [Real Capabilities vs. MVP Simulation](#en-mvp-scope)
- [Getting Started](#en-getting-started)
- [Testing](#en-testing)
- [Permissions & Platforms](#en-platforms)
- [Limitations & Roadmap](#en-roadmap)
- [Author](#en-author)

<a id="en-about"></a>

## About

**PharmAll** is an inclusive online pharmacy marketplace and price aggregator MVP for Kazakhstan (demo market: Almaty, currency: tenge `₸`), built for the **Bolashak** startup competition. It helps everyday shoppers, older adults, and people with visual, hearing, or motor impairments search for medicines, compare prices and live-like stock across nearby pharmacies, switch to certified INN generics, check drug-drug interactions, and share a cart with a family caregiver for review and payment.

**Core design principle:** no separate, dumbed-down app exclusively for seniors. PharmAll offers a clean, modern Material 3 experience for everyone while putting powerful accessibility modes one tap away.

<a id="en-screenshots"></a>

## Screenshots

| Search & Adaptive Header | Drug Detail Guide | Smart Cart & Generics | High Contrast (AAA) |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/search.png" width="210" alt="PharmAll home catalog search screen with adaptive header, voice search, prescription scanner, and category filters" /> | <img src="docs/screenshots/drug_detail.png" width="210" alt="PharmAll plain-language drug detail page showing indications, voiceover button, and best price" /> | <img src="docs/screenshots/smart_cart.png" width="210" alt="PharmAll Smart Cart showing selected medicines, quantity steppers, and one-tap cheaper generic swap" /> | <img src="docs/screenshots/high_contrast.png" width="210" alt="PharmAll High Contrast WCAG 2.1 AAA yellow-on-black accessibility mode" /> |

<a id="en-features"></a>

## Key Features

- **Typo-Tolerant Smart Search** (`DrugSearchEngine` + `TextNormalizer`):
  - Searches by trade name, active ingredient (INN), category, everyday symptoms, and synonyms.
  - Fixes wrong keyboard layout (`rjyrjh` → `конкор`), Latin transliteration (`konkor` → `конкор`), Kazakh alphabet normalization (`ә`, `ғ`, `қ`, `ң`, `ө`, `ұ`, `ү`, `һ`, `і`), and fuzzy Levenshtein matching.
  - Filter by 6 medication categories and OTC ("without prescription") toggle.
- **Voice Input & NLU Assistant** (`speech_to_text` + `VoiceIntentParser`):
  - Uses the device microphone (`ru_RU`) with streaming partial transcripts and a live sound level indicator; automatically stops TTS before listening to prevent audio feedback.
  - Detects intents: catalog search, multi-item voice cart additions with spoken quantities (e.g., *"Add two packs of Concor and Cardiomagnyl to cart"*), and voice commands for navigation and accessibility mode switching.
- **Full-Screen & Drug-Guide Text-to-Speech (TTS)** (`flutter_tts` + `TtsTextHumanizer`):
  - Reads any screen or full patient-friendly drug guide aloud, automatically preferring the most natural available Russian voice (`Neural` / `Natural` / `WaveNet`).
  - 6 playback speeds (`0.8×`, `1.0×`, `1.25×`, `1.5×`, `1.75×`, `2.0×`), pitch adjustment, optional auto-read on tab switch, and a persistent `VoiceoverPlayerBar`.
  - Text humanizer expands medical/address abbreviations and symbols (`мг`, `мкг`, `№`, `₸`, `ул.`, `пр.`, `МНН`, `ГОБМП`, `ОСМС`) and removes decorative emojis.
  - Mirrors announcements to the OS screen reader via `SemanticsService.announce` (TalkBack / VoiceOver).
- **Prescription, Box & DataMatrix Parser** (`OcrPrescriptionScanner`):
  - 4 modes: paper doctor prescription, medicine box, Kazakhstan DataMatrix marking code, and custom prescription text.
  - Fixes common OCR mistakes (`0` → `о`), maps medical Latin (`Concor`, `Lozap`, `Nimesil`, `Tab.`, `D.S.`, etc.), extracts pack quantities and dosing notes, and suggests cheaper certified generics.
  - Captures/picks real photos via `image_picker` (see [Real Capabilities vs. MVP Simulation](#en-mvp-scope) for current photo-OCR scope).
- **Plain-Language Drug Detail Page** (`DrugDetailScreen`):
  - Explains what the medicine is for, how it works, when and how to take it (meal relation + Morning / Afternoon / Evening schedule), key warnings, cheaper generic alternatives, and nearby pharmacy offers — with full-page and per-section voiceover.
- **Smart Cart Optimization** (`SmartCartOptimizer` + `GenericMatcher`):
  - Exact combinatorial optimization (`C(n,1) + C(n,2)`) across pharmacies (up to 2 neighboring pharmacies within `3.0 km`).
  - Computes 3 scenarios: **Cheapest** (allows splitting), **Single Pharmacy**, and **Fastest** (fresh stock SLA ≤ 10 min only).
  - One-tap generic swap with accurate proportional savings recalculation.
  - Kazakhstan 12-digit IIN validation (`IinValidator` with official check-digit verification and birth date/age/gender decoding) for e-prescription checks or 48-hour pharmacy price-lock reservations.
- **Caregiver Dashboard ("Family Account")** (`CaregiverDashboardScreen`):
  - Deep-link cart handoff via `pharmall://pharmall.kz/caregiver?req=...&sc=...&items=...` with a ready-to-share message for WhatsApp / SMS.
  - Automated drug-drug interaction check by INN (`CaregiverSafetyAnalyzer`: high / medium / low severity) plus generic swap suggestions.
  - **Care Plus** subscription (`1,500 ₸/month`): free delivery, waived service fee, auto-reorder toggle, and daily pill reminder schedule.
- **Inclusive Checkout** (`CheckoutScreen`):
  - Special "hand-to-hand" courier instructions: hearing-impaired (message/knock instead of calling), mobility-impaired (up to 10 min wait + mandatory floor delivery), and visually impaired (read out drug names and expiry dates upon handover).
  - 3 payment methods: Caregiver remote link, Kaspi Pay / card online (simulated), and pay on delivery after inspecting packages.
- **Patient Profile (Damumed / IIN)** (`DamumedAuthSheet`):
  - Demo sign-in via Damumed ID or a valid 12-digit IIN, showing OSMS/GOBMP status and linked e-prescriptions.

<a id="en-adaptive-search"></a>

## Smart Adaptive Search Header

The home catalog (`SearchScreen`) features a 3-layer collapsible search header:

1. **Collapsible top bar:** `AccessibilityAppBar` (title and quick accessibility controls).
2. **Pinned search bar:** a **single** `TextField` instance wrapped in `SafeArea(bottom: false)`, preserving query text, cursor position, focus, open keyboard, and voice input button during collapse/expand.
3. **Collapsible bottom extras:** Voice Search button, Prescription Scanner button, and horizontally scrollable category `FilterChip` bar.

Behavior & performance details:
- Smooth `220 ms` animation (`Curves.easeOutCubic`) scoped to `AnimatedBuilder` — no `setState` per scroll pixel.
- Respects the OS reduced-motion preference (`MediaQuery.disableAnimationsOf(context)`).
- Directional hysteresis prevents jitter from tiny finger movements: collapses after `26 px` downward scroll (`42 px` with tremor filter enabled), expands after `20 px` upward scroll (`34 px` with tremor filter) or upon returning to the top. Horizontal category scrolling is ignored.
- Hidden layers are excluded from TalkBack (`ExcludeSemantics`) and keyboard/focus traversal (`ExcludeFocus`) while collapsed.
- Automatically collapses when the soft keyboard opens on very short viewports (`height < 520 dp`).

<a id="en-accessibility"></a>

## Accessibility & Universal Design

Built around **WCAG 2.1 Level AAA** goals (high contrast, generous touch targets, and flexible text scaling):

| Setting | Standard Mode | 3 Buttons Mode | High Contrast (AAA) |
| --- | --- | --- | --- |
| Minimum touch target | `52 dp` | `64 dp` | `64 dp` |
| Effective text scale | `1.0×` – `2.0×` | ≥ `1.18×` (up to `2.0×`) | ≥ `1.28×` (up to `2.0×`) |
| Palettes | Light Material 3 (`#006B5B`) | Light Material 3 | **Yellow on Black**, **Black on Yellow**, **Black on White (21:1)** |
| Home layout | Catalog with adaptive header | 3 giant cards: Find Medicine, Repeat Last Order, Pharmacist / Family Help | High-contrast catalog with `3 dp` borders (≥ 19:1 contrast) |

Additional features:
- **Tremor Filter:** wider spacing between cards/buttons (`18 dp` / `12 dp`) and `64 dp+` tap targets.
- **Combined system + user text scaling** (`systemScale * settings.effectiveTextScale`, clamped to `0.85–2.0`) without disabling OS font scaling.
- **Responsive layout** adapted for `320×568` through `430×932 dp` viewports and open keyboards (`LayoutBuilder`, `MediaQuery`, automatic button stacking on narrow screens or text scale `> 135%`).
- **Screen-reader support:** explicit `Semantics` labels, tooltips, and `excludeSemantics` tuning for TalkBack / VoiceOver.
- **Persistence:** accessibility preferences are stored via `SharedPreferences`.

<a id="en-routes"></a>

## Screens & Routes

Routing uses `go_router` (`StatefulShellRoute.indexedStack`) with an adaptive bottom `NavigationBar` that hides while the keyboard is open:

| Route | Screen / Tab | Purpose |
| --- | --- | --- |
| `/` | `SearchScreen` / `ThreeButtonsHomeScreen` | Catalog search, adaptive header, voice/OCR, categories, or 3 Buttons mode |
| `/drug/:id` | `DrugDetailScreen` | Plain-language guide, dosing schedule, warnings, generic match, pharmacy prices |
| `/cart` | `SmartCartScreen` | 3 optimization scenarios, generic swaps, e-prescription check by IIN |
| `/caregiver` | `CaregiverDashboardScreen` | Caregiver view, deep link `?req=...&sc=...&items=...`, interactions, Care Plus |
| `/accessibility` | `AccessibilitySettingsScreen` | Damumed / IIN profile, interface modes, AAA palettes, text scale, TTS settings |
| `/checkout` | `CheckoutScreen` | Inclusive courier instructions, 3 payment options, reservation code, confirmation |

<a id="en-tech-stack"></a>

## Tech Stack

| Layer | Package / Tool | Version (`pubspec.yaml`) | Purpose |
| --- | --- | --- | --- |
| Framework | Flutter / Dart | Dart `^3.9.2` | Cross-platform Material 3 UI |
| State Management | `flutter_riverpod` | `^3.3.2` | Market, cart, TTS, accessibility, and profile state |
| Routing | `go_router` | `^17.2.3` | Declarative routes, bottom nav shell, and deep links |
| Local Storage | `shared_preferences` | `^2.5.5` | Persisting accessibility preferences |
| Text-to-Speech | `flutter_tts` | `^4.2.5` | Russian voiceover for screens and drug guides |
| Speech-to-Text | `speech_to_text` | `^7.4.0` | On-device microphone input and voice commands |
| Media Picker | `image_picker` | `^1.2.2` | Camera / gallery photo selection for prescriptions |
| Icons | `cupertino_icons` | `^1.0.8` | iOS icon set |
| Linting | `flutter_lints` | `^5.0.0` | Static analysis rules |

<a id="en-architecture"></a>

## Project Architecture

The app follows a **feature-first** structure separating `core`, `domain`, and `presentation`:

```text
pharmall/
├── docs/screenshots/                           # App UI screenshots for README
├── pubspec.yaml                                # Dependencies & version 1.0.0+1
├── test/
│   └── widget_test.dart                        # 9 unit and widget tests
└── lib/
    ├── main.dart                               # Entry point, ProviderScope, PharmallApp
    ├── core/
    │   ├── constants/app_constants.dart        # Business constants, SLA, deep link scheme
    │   ├── data/
    │   │   ├── market_repository.dart          # JSON parsing & SLA stock sync simulator
    │   │   ├── mock_api_client.dart            # Simulated network latency (latencyFactor)
    │   │   └── mock_data.dart                  # Demo dataset: 26 drugs, 9 pharmacies, 8 interactions
    │   ├── domain/models/                      # Drug, Pharmacy, PharmacyOffer, MarketSnapshot, UserProfile
    │   ├── providers/app_providers.dart        # Riverpod providers
    │   ├── router/app_router.dart              # GoRouter, bottom nav shell, VoiceoverPlayerBar
    │   ├── services/tts_service.dart           # TtsNotifier, TtsTextHumanizer, PageVoiceoverBuilder
    │   ├── theme/app_theme.dart                # Material 3 & 3 AAA high-contrast themes
    │   ├── utils/                              # formatters, geo, iin_validator, text_normalizer
    │   └── widgets/                            # AccessibilityAppBar, AccessibleDrugCard
    └── features/
        ├── auth/presentation/                  # damumed_auth_sheet.dart
        ├── caregiver/                          # domain/caregiver_request.dart + dashboard screen
        ├── checkout/                           # domain/checkout_models.dart + checkout screen
        ├── profile_accessibility/              # domain/accessibility_settings.dart + settings screen
        ├── search/                             # search_models, search_screen, drug_detail_screen,
        │                                       # three_buttons_home_screen, voice_and_ocr_sheets
        └── smart_cart/                         # cart_item, delivery_tariff, e_prescription_service,
                                                # generic_matcher, order_pricing, smart_cart_optimizer,
                                                # smart_cart_scenario, smart_cart_screen
```

```mermaid
flowchart LR
    Search["Search / Voice / OCR"] --> Detail["Drug Detail Guide"]
    Search --> Cart["Smart Cart"]
    Detail --> Cart
    Cart --> Optimizer["SmartCartOptimizer\n(3 scenarios, up to 2 pharmacies ≤ 3 km)"]
    Optimizer --> Checkout["Inclusive Checkout\n(courier instructions)"]
    Optimizer --> Caregiver["Caregiver Dashboard\n(deep link + INN interactions)"]
    Caregiver --> Checkout
```

<a id="en-economics"></a>

## Business Logic & MVP Constants

Defined in [`app_constants.dart`](lib/core/constants/app_constants.dart), [`delivery_tariff.dart`](lib/features/smart_cart/domain/delivery_tariff.dart), and [`order_pricing.dart`](lib/features/smart_cart/domain/order_pricing.dart):

| Constant | Value | Details |
| --- | --- | --- |
| Platform service fee | `150 ₸` | `0 ₸` when cart is empty or Care Plus is active |
| Care Plus subscription | `1,500 ₸/month` | Free delivery, `0 ₸` service fee, auto-reorder, pill schedule |
| Partner take rate (B2B) | `7%` | Charged to pharmacy, excluded from customer receipt |
| Courier delivery tariff | `390 ₸ + 90 ₸/km` | Rounded up to `10 ₸`; minimum ETA `25 min` |
| Stock freshness SLA | `≤ 10 min` | Required for the **Fastest** scenario |
| Order splitting | up to `2` pharmacies | Neighboring pharmacies within `3.0 km` |
| Rx reservation hold | `48 hours` | Price-locked pickup reservation |
| Deep link scheme | `pharmall://pharmall.kz/caregiver` | Query params: `req`, `sc`, `items` (`id:qty:rxCode`) |

<a id="en-mvp-scope"></a>

## Real Capabilities vs. MVP Simulation

| Module | Real On-Device / Local Logic | Simulated / Mocked for MVP |
| --- | --- | --- |
| Voice Input | Device mic (`speech_to_text`, `ru_RU`), `VoiceIntentParser` (NLU) | — |
| Text-to-Speech | Native engine (`flutter_tts`), voice picker, `TtsTextHumanizer`, `SemanticsService` | Fallback word progress timer when engine is unavailable |
| Prescription Scanner | Camera/gallery picker (`image_picker`), `OcrPrescriptionScanner` text parser (Latin, OCR typos, generic match) | No bundled ML OCR engine yet: if the filename has no drug name, prescription text is entered/edited in the field below |
| Catalog & Pharmacies | Client-side search, optimization, and pricing | Local JSON (`mock_data.dart`): **26 drugs** (13 original/generic pairs across 6 categories), **9 Almaty pharmacies** (8 API-simulated, 1 file-based), **8 interaction rules**, **2 past orders** |
| Stock Sync | Real-time state updates | Accelerated simulator tick (`20 s` = 1 simulated minute) |
| Damumed / eGov & IIN | Official Kazakhstan 12-digit IIN check-digit validation and metadata decoding | 2 demo accounts, 4 local e-prescriptions, demo fallback for any valid IIN |
| Payments & DataMatrix | Order summary, totals, order number, and reservation code generation | Kaspi Pay / card checkout and DataMatrix registry check are simulated |

<a id="en-getting-started"></a>

## Getting Started

Prerequisites: Flutter SDK (supporting Dart `^3.9.2`), Android SDK (for Android) or Xcode (for iOS).

```bash
git clone https://github.com/ShadowNoYami/PharmAll.git
cd PharmAll
flutter pub get
flutter run
```

Analyze, test, and build a release APK locally:

```bash
flutter analyze
flutter test
flutter build apk --release
```

The generated APK is written to `build/app/outputs/flutter-apk/app-release.apk`.

> [!NOTE]
> No prebuilt APK is currently published in GitHub Releases. Note that the Android release configuration in [`android/app/build.gradle.kts`](android/app/build.gradle.kts) currently uses `signingConfigs.getByName("debug")` for MVP testing; production distribution requires a custom release keystore and a unique `applicationId`.

<a id="en-testing"></a>

## Testing

[`test/widget_test.dart`](test/widget_test.dart) includes **9 automated tests** (4 unit tests and 5 widget tests):

- `SmartCartOptimizer` 3-scenario optimization, `GenericMatcher` INN lookup, and Kazakhstan `IinValidator` checks.
- `OcrPrescriptionScanner` parsing of Russian text, medical Latin, and OCR typos (`0` → `о`).
- `VoiceIntentParser` spoken quantity/intent handling, `TtsTextHumanizer` output, and 6 TTS speed presets.
- `CartNotifier` proportional generic savings recalculation and `0` service fee on empty carts (`OrderPricing`).
- End-to-end widget flow: IIN login, TTS start/stop & speed change, drug detail page, and 3 Buttons mode.
- Compact phone (`360×780`) overflow checks for 3 Buttons mode and the Caregiver tab.
- Responsive audit across `320×568`, `360×640`, `393×852`, and `430×932 dp` at `100%` and `200%` text scaling, with open keyboard and High Contrast mode.
- `CheckoutScreen` completed-order reset and back navigation behavior.
- Smart adaptive search header collapse/expand, micro-jitter hysteresis, and search input retention while collapsed.

> Hardware microphone, camera, real TTS voice quality, and TalkBack / VoiceOver navigation should be verified on a physical Android or iOS device.

<a id="en-platforms"></a>

## Permissions & Platforms

- **Android** (`android/app/src/main/AndroidManifest.xml`): `RECORD_AUDIO`, `INTERNET`, `CAMERA`; `<queries>` entries for `PROCESS_TEXT`, `RecognitionService`, and `TTS_SERVICE`. `applicationId`: `com.example.pharmall`.
- **iOS** (`ios/Runner/Info.plist`): usage descriptions for microphone, speech recognition, camera, and photo library.
- **Other platforms:** standard Flutter scaffolds exist for `web/`, `windows/`, `linux/`, and `macos/` (Android is the primary target for the MVP).

<a id="en-roadmap"></a>

## Limitations & Roadmap

- **License:** no license file has been added yet (`publish_to: 'none'`).
- **Android signing:** currently uses the debug keystore and placeholder `applicationId` (`com.example.pharmall`).
- **Path to production:**
  - Connect a real pharmacy aggregator backend, Kazakhstan State Drug Register catalog, and pharmacy ERP/POS stock sync.
  - Add on-device/cloud OCR (e.g., Google ML Kit / Vision API) for automatic prescription text extraction and live DataMatrix scanning.
  - Integrate live Damumed / eGov Mobile APIs, Kaspi Pay, and Kazakhstan's national drug serialization registry.
  - Add Kazakh and English UI localization (`l10n`).
  - Configure production signing, CI/CD, and physical-device usability testing with older adults and TalkBack users.

<a id="en-author"></a>

## Author

**Rassul Gafurov** — [@ShadowNoYami](https://github.com/ShadowNoYami)

---

<a id="ru"></a>

# Русский

## Содержание

- [О проекте](#ru-about)
- [Скриншоты](#ru-screenshots)
- [Ключевые возможности](#ru-features)
- [Умная адаптивная панель поиска](#ru-adaptive-search)
- [Доступность и универсальный дизайн](#ru-accessibility)
- [Экраны и маршруты](#ru-routes)
- [Технологический стек](#ru-tech-stack)
- [Архитектура проекта](#ru-architecture)
- [Бизнес-логика и константы MVP](#ru-economics)
- [Реальная функциональность и симуляция (MVP)](#ru-mvp-scope)
- [Быстрый старт](#ru-getting-started)
- [Тестирование](#ru-testing)
- [Права доступа и платформы](#ru-platforms)
- [Ограничения и план развития](#ru-roadmap)
- [Автор](#ru-author)

<a id="ru-about"></a>

## О проекте

**PharmAll** — универсальный инклюзивный маркетплейс-агрегатор аптек Казахстана, созданный для стартап-конкурса **Bolashak** (демо-рынок: г. Алматы, валюта: `₸`). Приложение помогает обычным покупателям, пожилым людям и людям с нарушениями зрения, слуха или моторики быстро находить лекарства, сравнивать цены и наличие в аптеках рядом, безопасно подбирать сертифицированные аналоги (дженерики) по МНН, проверять совместимость препаратов и передавать корзину на оплату близким.

**Главный принцип дизайна:** никаких отдельных «упрощённых» приложений исключительно для пенсионеров. PharmAll сохраняет современный интерфейс Material 3 для всех пользователей и позволяет в один клик включать нужные функции доступности.

<a id="ru-screenshots"></a>

## Скриншоты

| Поиск и умная шапка | Карточка препарата | Умная корзина | Контрастный режим AAA |
| :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/search.png" width="210" alt="Главный экран поиска PharmAll с адаптивной шапкой, голосовым поиском, сканером рецептов и категориями" /> | <img src="docs/screenshots/drug_detail.png" width="210" alt="Карточка препарата PharmAll с понятным описанием, озвучкой и лучшей ценой" /> | <img src="docs/screenshots/smart_cart.png" width="210" alt="Умная корзина PharmAll с выбранными лекарствами и заменой на дешёвый аналог в 1 нажатие" /> | <img src="docs/screenshots/high_contrast.png" width="210" alt="Контрастный режим PharmAll WCAG 2.1 AAA жёлтый на чёрном" /> |

<a id="ru-features"></a>

## Ключевые возможности

- **Умный поиск с защитой от опечаток** (`DrugSearchEngine` + `TextNormalizer`):
  - Поиск по торговому названию, действующему веществу (МНН), категории, симптомам («от давления», «от изжоги», «от боли») и синонимам.
  - Исправление ошибочной раскладки клавиатуры (`rjyrjh` → `конкор`), транслитерации (`konkor` → `конкор`), нормализация казахских букв (`ә`, `ғ`, `қ`, `ң`, `ө`, `ұ`, `ү`, `һ`, `і`) и нечёткое сопоставление по расстоянию Левенштейна.
  - Фильтрация по 6 категориям и признаку «Без рецепта».
- **Голосовой ввод и NLU-помощник** (`speech_to_text` + `VoiceIntentParser`):
  - Запись с реального микрофона (`ru_RU`), потоковое отображение текста и индикатор громкости; перед запуском записи автоматически останавливается TTS, чтобы микрофон не ловил голос приложения.
  - Распознавание намерений: поиск по каталогу, добавление нескольких препаратов в корзину с числительными (например, *«Добавь в корзину две упаковки Конкор и Кардиомагнил»*) и голосовые команды управления режимами и навигацией.
- **Озвучивание экранов и карточек лекарств (TTS)** (`flutter_tts` + `TtsTextHumanizer`):
  - Подробное чтение любого экрана и инструкции к препарату с автоматическим подбором наиболее естественного русского голоса (`Neural` / `Natural` / `WaveNet`).
  - 6 скоростей чтения (`0.8×`, `1.0×`, `1.25×`, `1.5×`, `1.75×`, `2.0×`), плавная настройка тембра, переключатель авточтения при смене вкладок и мини-плеер `VoiceoverPlayerBar`.
  - Гуманизация текста: расшифровка сокращений (`мг` → «миллиграмм», `мкг` → «микрограмм», `№` → «номер», `₸` → «тенге», `ул.`, `пр.`, `г. Алматы`, `МНН`, `ГОБМП`, `ОСМС`) и удаление декоративных символов.
  - Дублирование объявлений в системный экранный диктор (`SemanticsService.announce` для TalkBack / VoiceOver).
- **Разбор рецептов, упаковок и маркировки** (`OcrPrescriptionScanner`):
  - 4 режима: бумажный рецепт врача, упаковка таблеток, DataMatrix-код маркировки РК и произвольный текст назначения.
  - Исправление типичных ошибок OCR (`0` → `о`), словарь медицинской латыни (`Concor`, `Lozap`, `Nimesil`, `Tab.`, `D.S.` и др.), извлечение количества упаковок и схемы приёма, автоматический подбор более дешёвого аналога РК.
  - Загрузка фото с камеры или из галереи через `image_picker` (подробнее о текущих ограничениях фото-OCR см. раздел [Реальная функциональность и симуляция](#ru-mvp-scope)).
- **Понятная карточка лекарства** (`DrugDetailScreen`):
  - Объяснение простыми словами на первом экране: для чего применяется, как работает, когда и как принимать (связь с едой, шкала «Утро / День / Вечер»), важные предупреждения, сертифицированный аналог и цены в аптеках города с поэкранной и посекционной озвучкой.
- **«Умная корзина» и оптимизация заказа** (`SmartCartOptimizer` + `GenericMatcher`):
  - Комбинаторный подбор (`C(n,1) + C(n,2)`) по аптекам города (максимум 2 соседние аптеки в радиусе `3,0 км`).
  - 3 готовых сценария расчёта: **«Самая низкая цена»** (с возможным разбиением), **«Всё в одной аптеке»** и **«Быстрее всего»** (только аптеки со свежими остатками по SLA ≤ 10 мин).
  - Замена оригинала на сертифицированный дженерик в 1 нажатие с точным пересчётом экономии.
  - Проверка электронных рецептов по ИИН РК (`IinValidator` с официальной проверкой контрольного разряда и расшифровкой даты рождения, возраста и пола) или оформление брони в аптеке на 48 часов.
- **Кабинет опекуна («Семейный аккаунт»)** (`CaregiverDashboardScreen`):
  - Передача собранной корзины близкому через deep link `pharmall://pharmall.kz/caregiver?req=...&sc=...&items=...` (готовый текст для WhatsApp / SMS).
  - Автоматическая проверка лекарственной совместимости по МНН (`CaregiverSafetyAnalyzer`, уровни риска: высокий / средний / низкий) и предложения замены на дженерики.
  - Подписка **«Забота Плюс»** (`1 500 ₸/мес`): бесплатная доставка, отмена сервисного сбора, автоповтор заказа и дневной трекер приёма таблеток.
- **Инклюзивное оформление заказа** (`CheckoutScreen`):
  - Специальные инструкции для курьера («передача строго в руки»): для слабослышащих (не звонить, писать в чат / постучать), маломобильных (ожидание до 10 мин, обязательный подъём на этаж) и незрячих (озвучить названия препаратов и сроки годности).
  - 3 способа оплаты: удалённая ссылка опекуну, Kaspi Pay / карта онлайн (симуляция), оплата при получении после проверки упаковок.
- **Профиль пациента (Damumed / ИИН)** (`DamumedAuthSheet`):
  - Демо-вход по Damumed ID или валидному 12-значному ИИН, просмотр статуса ОСМС/ГОБМП и привязанных электронных рецептов.

<a id="ru-adaptive-search"></a>

## Умная адаптивная панель поиска

На главном экране каталога (`SearchScreen`) реализована трёхслойная динамическая верхняя панель:

1. **Верхний сворачиваемый слой:** `AccessibilityAppBar` (заголовок и быстрые переключатели).
2. **Закреплённое поле поиска:** **единый** экземпляр `TextField` внутри `SafeArea(bottom: false)` — при сворачивании сохраняет текст, курсор, фокус, открытую клавиатуру и кнопку голосового ввода.
3. **Нижний сворачиваемый слой:** кнопки «Голосовой поиск», «Сканер рецепта» и горизонтальная полоса категорий (`FilterChip`).

Особенности поведения:
- Плавная анимация `220 мс` (`Curves.easeOutCubic`) локализована в `AnimatedBuilder` без вызова `setState` на каждый пиксель прокрутки.
- Поддержка системной настройки уменьшения анимации (`MediaQuery.disableAnimationsOf(context)`).
- Направленный гистерезис против дребезга от мелких движений пальца: сворачивание после `26 px` прокрутки вниз (`42 px` при включённом фильтре тремора), раскрытие после `20 px` вверх (`34 px` при фильтре тремора) или при возврате к началу списка. Горизонтальный скролл категорий игнорируется.
- В свёрнутом состоянии скрытые элементы исключаются из дерева TalkBack (`ExcludeSemantics`) и фокуса (`ExcludeFocus`).
- Автосворачивание при открытой клавиатуре на очень низких экранах (`height < 520 dp`).

<a id="ru-accessibility"></a>

## Доступность и универсальный дизайн

Ориентир реализации — **WCAG 2.1 Level AAA** (максимальный контраст, крупные зоны нажатия и гибкое масштабирование):

| Параметр | Стандартный режим | Режим «3 Кнопки» | Для слабовидящих (AAA) |
| --- | --- | --- | --- |
| Минимальная область нажатия | `52 dp` | `64 dp` | `64 dp` |
| Эффективный масштаб шрифта | `1.0×` – `2.0×` | не ниже `1.18×` (до `2.0×`) | не ниже `1.28×` (до `2.0×`) |
| Цветовые схемы | Светлая Material 3 (`#006B5B`) | Светлая Material 3 | **Жёлтый на чёрном**, **Чёрный на жёлтом**, **Чёрный на белом (21:1)** |
| Главный экран | Каталог с умной шапкой | 3 крупные карточки: «Найти лекарство», «Повторить прошлый заказ», «Помощь фармацевта или близких» | Каталог с толстыми рамками `3 dp` и контрастностью ≥ 19:1 |

Дополнительно реализованы:
- **Фильтр тремора рук:** увеличенные отступы между карточками и кнопками (`18 dp` / `12 dp`) и зоны нажатия от `64 dp`.
- **Системное + пользовательское масштабирование** (`systemScale * settings.effectiveTextScale`, ограничение `0.85–2.0`) без отключения системного шрифта.
- **Адаптация вёрстки** под экраны от `320×568` до `430×932 dp` и открытую клавиатуру (`LayoutBuilder`, `MediaQuery`, перенос кнопок в колонку при узкой ширине или шрифте `> 135%`).
- **Семантические подписи** (`Semantics`, `tooltip`, `excludeSemantics`) для корректной работы TalkBack и VoiceOver.
- **Сохранение настроек доступности** между запусками через `SharedPreferences`.

<a id="ru-routes"></a>

## Экраны и маршруты

Навигация построена на `go_router` (`StatefulShellRoute.indexedStack`) с нижней панелью вкладок, скрывающейся при открытой клавиатуре:

| Маршрут | Экран / Вкладка | Назначение |
| --- | --- | --- |
| `/` | `SearchScreen` / `ThreeButtonsHomeScreen` («Лекарства» / «3 Кнопки») | Поиск, умная шапка, голос, сканер рецептов, категории или режим из 3 кнопок |
| `/drug/:id` | `DrugDetailScreen` | Понятное описание лекарства, схема приёма, предупреждения, аналог и цены в аптеках |
| `/cart` | `SmartCartScreen` («Корзина») | 3 сценария оптимизации, замена на дженерики, проверка е-рецепта по ИИН |
| `/caregiver` | `CaregiverDashboardScreen` («Близкие») | Кабинет опекуна, обработка deep link `?req=...&sc=...&items=...`, проверка взаимодействий, «Забота Плюс» |
| `/accessibility` | `AccessibilitySettingsScreen` («Удобство») | Профиль Damumed / ИИН, режимы интерфейса, контрастные схемы, размер текста, настройки TTS |
| `/checkout` | `CheckoutScreen` | Инклюзивные инструкции курьеру, 3 способа оплаты, код брони и подтверждение заказа |

<a id="ru-tech-stack"></a>

## Технологический стек

| Категория | Пакет / Инструмент | Версия (`pubspec.yaml`) | Назначение |
| --- | --- | --- | --- |
| Фреймворк | Flutter / Dart | Dart `^3.9.2` | Кроссплатформенный UI (Material 3) |
| Состояние | `flutter_riverpod` | `^3.3.2` | Провайдеры рынка, корзины, TTS, доступности и профиля |
| Навигация | `go_router` | `^17.2.3` | Декларативная маршрутизация, вкладки и deep links |
| Хранилище | `shared_preferences` | `^2.5.5` | Сохранение настроек доступности |
| Синтез речи | `flutter_tts` | `^4.2.5` | Озвучивание страниц и карточек на русском языке |
| Распознавание речи | `speech_to_text` | `^7.4.0` | Голосовой поиск и команды через микрофон |
| Камера / галерея | `image_picker` | `^1.2.2` | Выбор фото рецепта или упаковки препарата |
| Иконки | `cupertino_icons` | `^1.0.8` | Набор иконок iOS |
| Линтер | `flutter_lints` | `^5.0.0` | Правила статического анализа |

<a id="ru-architecture"></a>

## Архитектура проекта

Проект организован по принципу **feature-first** с чётким разделением `core`, `domain` и `presentation`:

```text
pharmall/
├── docs/screenshots/                           # Скриншоты интерфейса для README
├── pubspec.yaml                                # Зависимости и версия 1.0.0+1
├── test/
│   └── widget_test.dart                        # 9 unit- и widget-тестов
└── lib/
    ├── main.dart                               # Точка входа, ProviderScope, PharmallApp
    ├── core/
    │   ├── constants/app_constants.dart        # Бизнес-константы, SLA, deep link схема
    │   ├── data/
    │   │   ├── market_repository.dart          # Парсинг JSON и симуляция SLA-синхронизации остатков
    │   │   ├── mock_api_client.dart            # Имитация сетевой задержки (latencyFactor)
    │   │   └── mock_data.dart                  # Демо-данные: 26 препаратов, 9 аптек, 8 взаимодействий
    │   ├── domain/models/                      # Drug, Pharmacy, PharmacyOffer, MarketSnapshot, UserProfile
    │   ├── providers/app_providers.dart        # Riverpod-провайдеры состояния приложения
    │   ├── router/app_router.dart              # GoRouter, нижняя навигация, VoiceoverPlayerBar
    │   ├── services/tts_service.dart           # TtsNotifier, TtsTextHumanizer, PageVoiceoverBuilder
    │   ├── theme/app_theme.dart                # Темы Material 3 и 3 контрастные схемы AAA
    │   ├── utils/                              # formatters, geo, iin_validator, text_normalizer
    │   └── widgets/                            # AccessibilityAppBar, AccessibleDrugCard
    └── features/
        ├── auth/presentation/                  # damumed_auth_sheet.dart
        ├── caregiver/                          # domain/caregiver_request.dart + dashboard screen
        ├── checkout/                           # domain/checkout_models.dart + checkout screen
        ├── profile_accessibility/              # domain/accessibility_settings.dart + settings screen
        ├── search/                             # search_models, search_screen, drug_detail_screen,
        │                                       # three_buttons_home_screen, voice_and_ocr_sheets
        └── smart_cart/                         # cart_item, delivery_tariff, e_prescription_service,
                                                # generic_matcher, order_pricing, smart_cart_optimizer,
                                                # smart_cart_scenario, smart_cart_screen
```

```mermaid
flowchart LR
    Search["Поиск / Голос / OCR"] --> Detail["Карточка лекарства"]
    Search --> Cart["Умная корзина"]
    Detail --> Cart
    Cart --> Optimizer["SmartCartOptimizer\n(3 сценария, до 2 аптек ≤ 3 км)"]
    Optimizer --> Checkout["Оформление заказа\n(инструкции курьеру)"]
    Optimizer --> Caregiver["Кабинет опекуна\n(deep link + совместимость МНН)"]
    Caregiver --> Checkout
```

<a id="ru-economics"></a>

## Бизнес-логика и константы MVP

Все параметры заданы в [`app_constants.dart`](lib/core/constants/app_constants.dart), [`delivery_tariff.dart`](lib/features/smart_cart/domain/delivery_tariff.dart) и [`order_pricing.dart`](lib/features/smart_cart/domain/order_pricing.dart):

| Параметр | Значение | Описание |
| --- | --- | --- |
| Сервисный сбор | `150 ₸` | `0 ₸` при пустой корзине или подписке «Забота Плюс» |
| Подписка «Забота Плюс» | `1 500 ₸/мес` | Бесплатная доставка, `0 ₸` сервисный сбор, автоповтор и график приёма |
| B2B-комиссия с аптеки | `7%` | В чек покупателя не входит (`partnerTakeRate`) |
| Тариф курьера | `390 ₸ + 90 ₸/км` | Округление вверх до `10 ₸`; минимум `25 мин` на доставку |
| Свежесть остатков (SLA) | `≤ 10 мин` | Условие включения аптеки в сценарий «Быстрее всего» |
| Разбиение заказа | до `2` аптек | Только соседние аптеки на расстоянии ≤ `3,0 км` |
| Бронь рецептурного препарата | `48 часов` | Фиксация цены при выкупе в аптеке |
| Deep link схема | `pharmall://pharmall.kz/caregiver` | Параметры: `req`, `sc`, `items` (`id:qty:rxCode`) |

<a id="ru-mvp-scope"></a>

## Реальная функциональность и симуляция (MVP)

Для прозрачности оценки проекта ниже разделено, что работает локально на устройстве, а что имитирует серверную часть:

| Модуль | Реальная реализация | Симуляция / демо-данные MVP |
| --- | --- | --- |
| Голосовой ввод | Микрофон (`speech_to_text`, `ru_RU`), `VoiceIntentParser` (NLU) | — |
| Озвучивание (TTS) | Системный движок (`flutter_tts`), выбор голоса, `TtsTextHumanizer`, TalkBack `SemanticsService` | Резервный таймер прогресса слов при недоступности движка |
| Сканер рецептов (OCR) | Съёмка / выбор фото (`image_picker`), полный текстовый парсер `OcrPrescriptionScanner` (латынь, опечатки, дженерики) | Извлечение текста прямо с изображения (ML OCR) пока не подключено: при фото без названия в имени файла текст вводится/редактируется в поле ниже |
| Каталог и аптеки | Клиентская оптимизация, поиск и расчёт экономии | Локальный JSON (`mock_data.dart`): **26 препаратов** (13 пар оригинал/дженерик в 6 категориях), **9 аптек Алматы** (8 API-имитация, 1 файловый обмен), **8 правил взаимодействий**, **2 прошлых заказа** |
| Синхронизация остатков | Обновление состояния в реальном времени | Ускоренный симулятор опроса (`20 с` = 1 мин модельного времени) |
| Damumed / eGov и ИИН | Полная валидация контрольного разряда ИИН РК и расшифровка даты рождения/пола | Демо-профили (`2` аккаунта), локальные е-рецепты (`4` записи) с демо-фолбэком для любого валидного ИИН |
| Оплата и маркировка | Расчёт чека и сценариев, создание номера заказа и кода брони | Kaspi Pay / карта онлайн и проверка DataMatrix в реестре РК имитируются |

<a id="ru-getting-started"></a>

## Быстрый старт

Требования: установленный Flutter SDK (с поддержкой Dart `^3.9.2`), Android SDK (для Android) или Xcode (для iOS).

```bash
git clone https://github.com/ShadowNoYami/PharmAll.git
cd PharmAll
flutter pub get
flutter run
```

Проверка кода, тесты и локальная сборка релизного APK:

```bash
flutter analyze
flutter test
flutter build apk --release
```

Готовый файл появится по пути `build/app/outputs/flutter-apk/app-release.apk`.

> [!NOTE]
> Готовый APK пока не опубликован в GitHub Releases. Обратите внимание, что релизная сборка Android в [`android/app/build.gradle.kts`](android/app/build.gradle.kts) сейчас подписана debug-ключом (`signingConfigs.getByName("debug")`) для тестирования MVP — для публикации в Google Play потребуется собственный release keystore и уникальный `applicationId`.

<a id="ru-testing"></a>

## Тестирование

В [`test/widget_test.dart`](test/widget_test.dart) находятся **9 автоматизированных тестов** (4 unit-теста и 5 widget-тестов):

- Расчёт 3 сценариев в `SmartCartOptimizer`, подбор аналогов в `GenericMatcher` и валидация/расшифровка ИИН РК (`IinValidator`).
- Разбор русского текста, медицинской латыни и OCR-опечаток (`0` → `о`) в `OcrPrescriptionScanner`.
- Обработка разговорных команд и количеств в `VoiceIntentParser`, работа `TtsTextHumanizer` и 6 скоростей TTS.
- Точный пересчёт экономии по дженерикам и нулевой сервисный сбор для пустой корзины (`CartNotifier`, `OrderPricing`).
- Интеграционный сценарий: вход по ИИН, запуск/остановка озвучки, смена скорости TTS, карточка препарата и режим «3 Кнопки».
- Проверка компактного экрана `360×780` (режим «3 Кнопки» и вкладка «Близкие»).
- Адаптивный аудит всех экранов и режимов на размерах `320×568`, `360×640`, `393×852`, `430×932 dp` при масштабе текста `100%` и `200%`, с открытой клавиатурой и в режиме High Contrast.
- Сброс завершённого заказа и наличие кнопки «Назад» в `CheckoutScreen`.
- Поведение умной адаптивной панели поиска при прокрутке вниз/вверх, игнорировании микроколебаний (гистерезис) и вводе текста в свёрнутом состоянии.

> Проверка реального микрофона, камеры, качества голосов TTS и навигации с TalkBack / VoiceOver требует тестирования на физическом Android- или iOS-устройстве.

<a id="ru-platforms"></a>

## Права доступа и платформы

- **Android** (`android/app/src/main/AndroidManifest.xml`): `RECORD_AUDIO`, `INTERNET`, `CAMERA`; `<queries>` для `PROCESS_TEXT`, `RecognitionService` и `TTS_SERVICE`. `applicationId`: `com.example.pharmall`.
- **iOS** (`ios/Runner/Info.plist`): описания использования микрофона, распознавания речи, камеры и фотогалереи.
- **Прочие платформы:** в репозитории присутствуют стандартные Flutter-директории `web/`, `windows/`, `linux/`, `macos/` (основная целевая платформа MVP — Android).

<a id="ru-roadmap"></a>

## Ограничения и план развития

- **Лицензия:** файл лицензии пока не добавлен (`publish_to: 'none'`).
- **Подпись Android:** используется debug keystore и временный `applicationId` (`com.example.pharmall`).
- **План перехода от MVP к продакшену:**
  - Подключение реального backend API агрегатора, каталога Государственного реестра ЛС РК и синхронизации остатков с аптечными ERP/POS-системами.
  - Интеграция on-device/cloud OCR (например, Google ML Kit / Vision API) для автоматического извлечения текста с фото рецепта и сканирования DataMatrix.
  - Настоящая интеграция с Damumed / eGov Mobile, платёжным шлюзом Kaspi Pay и системой цифровой маркировки ЛС РК.
  - Добавление казахской и английской локализации интерфейса (`l10n`).
  - Настройка release-подписи, CI/CD и расширенное тестирование на реальных устройствах с участием пожилых пользователей и пользователей TalkBack.

<a id="ru-author"></a>

## Автор

**Rassul Gafurov** — [@ShadowNoYami](https://github.com/ShadowNoYami)

# DevFest Vientiane Interactive Flutter Deck Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the finalized **18-slide**, bright-projector-proof interactive `flutter_deck` presentation (**"From Text to Pixels & Widgets: Practical Flutter + AI with Gemini"**) styled with the official DevFest 2026 Brand Guidelines inside `lib/presentation/main_deck.dart`, matching the approved HTML5 reference in `docs/presentation_preview/` and embedding the repo's real live Flutter widgets, Flame 2D lanyard, GLSL shaders, 3D headphones, full A2UI chat, and fullscreen golden-hour Realistic 3D Island Q&A finale.

**Architecture:** Keep `lib/main.dart` untouched by introducing `lib/presentation/main_deck.dart` powered by `flutter_deck: 0.29.0` (native `package:flutter/material.dart`). Reuse the 5 approved calm Kawaii Manga artworks directly from `docs/presentation_preview/img/` (copied into `assets/slides/` plus 1 matching `sample_stage_selfie.png`), official DevFest 2026 vector `CustomPainter`s, strict cross-slide 3D GPU gating (`ActiveSlideGpuGate`), keyboard focus guarding (`DeckKeyboardGuard`), and an 8-second-timeout offline-safe `DeckGeminiMascotService`.

**Tech Stack:** Flutter `3.50.1` (FVM, Dart `3.13.5`), `flutter_deck: 0.29.0`, `qr_flutter: ^4.1.0`, `flutter_scene: ^0.24.6`, `flame: ^1.38.2`, `a2ui_flutter: ^0.5.0`, `firebase_ai: ^5.1.0`, `image_picker: ^1.2.4`.

**Spec:** [docs/superpowers/specs/2026-11-29-devfest-flutter-deck-design.md](file:///Users/pikmin/Documents/flutter_genui_mascot/docs/superpowers/specs/2026-11-29-devfest-flutter-deck-design.md)  
**HTML Visual Reference:** [docs/presentation_preview/index.html](file:///Users/pikmin/Documents/flutter_genui_mascot/docs/presentation_preview/index.html)

## Global Constraints

- Always invoke Flutter via `/Users/pikmin/fvm/versions/3.50.1/bin/flutter`.
- Pin `flutter_deck: 0.29.0` (exact native `package:flutter/material.dart` compatibility; do **not** upgrade to `0.30.0`).
- Official Talk Title verbatim: `From Text to Pixels & Widgets` / subtitle `Practical Flutter + AI with Gemini`.
- Official DevFest 2026 palette verbatim: Off White `#F0F0F0`, Black 02 `#1E1E1E`, Core (`#4285F4`, `#34A853`, `#F9AB00`, `#EA4335`), Pastels (`#C3ECF6`, `#CCF6C5`, `#FFE7A5`, `#F8D8D8` — primary button/card fills for calm tone), Halftones (`#57CAFF`, `#5CDB6D`, `#FFD427`, `#FF7DAF` — syntax & dot accents only).
- **Minimal slide chrome:** NO repeated `"GDG DevFest Vientiane · Amorn Apichattanakul"` footer on every page (only minimal bottom-right `XX / 18` pill on Slides 2–17), NO top-right `ACT`/`LEVEL` pills anywhere, keyword-only copy, properly formatted multi-line Dart & JSON code blocks.
- Speaker identity verbatim: `Amorn Apichattanakul`, `Flutter GDE @ KBTG`, location `Vientiane`, year `2026`, single easy-to-swap `kDeckRepoUrl` constant.
- Single-window native macOS target (no WebSocket Presenter View server, no `camera_macos` plugin or macOS camera entitlements).
- Existing mobile app (`lib/main.dart`) behavior and all 99 existing tests must remain 100% green.
- Git root is `/Users/pikmin/Documents` — always `git add` explicit paths inside `flutter_genui_mascot/` only.

## Review Focus

1. **Keyboard collision while typing inside live demos (`Slides 12, 16`):** Pressing `ArrowLeft`, `ArrowRight`, `Space`, `PageUp`, or `PageDown` while an `EditableText` has focus must edit text and must **not** navigate slides; when unfocused, slide navigation works normally. *(Pinned in Task 3)*
2. **Cross-slide 3D GPU overlap (`Slides 14, 15, 16, 18`):** Only the currently active slide may mount its `SceneView` child; navigating away must immediately unmount the outgoing 3D subtree. *(Pinned in Task 3)*
3. **Captive-portal Wi-Fi stall or Gemini failure on Slide 12:** `DeckGeminiMascotService` must immediately return bundled `fallback_sinouk_slip.png` PNG bytes when `isOffline == true`, and must fall back cleanly within its timeout when a live generator throws or hangs. *(Pinned in Task 3)*
4. **Island finale choreography without regressing mobile defaults:** `IslandSceneScreen` must honor `initialQuality: IslandQuality.normal` on Slide 15, hide HUD + suppress arrival auto-fireworks when `presentationMode: true` on Slide 18 while firing on `fireworksTrigger` increments, and keep default `IslandSceneScreen(savingsData: ...)` booting in `IslandQuality.superUltraRealistic` for mobile. *(Pinned in Task 1)*
5. **Projector layout overflow across 16:9 (`1280×720`) and 16:10 (`1440×900`):** All 18 slides must build cleanly at both viewport sizes with zero `RenderFlex` overflow errors, zero repeated speaker footers, and non-empty `speakerNotes` metadata. *(Pinned in Task 6)*

---

## Execution Waves (Parallel-Safe)

- **Wave 1 (Parallel, disjoint files):**
  - **Task 1:** Dependencies (`pubspec.yaml`) + minimal backwards-compatible widget hooks (`lib/catalog.dart`, `lib/three_d/island/scene_app.dart`, `lib/main.dart`).
  - **Task 2:** Copy the 5 approved calm Kawaii Manga PNGs from `docs/presentation_preview/img/` into `assets/slides/` + generate 1 matching calm-palette `assets/slides/sample_stage_selfie.png`.
- **Wave 2 (After Task 1 `flutter pub get`):**
  - **Task 3:** Deck foundation (`deck_config.dart`, `deck_theme.dart`, `devfest_motifs.dart`, `deck_guards.dart`, `deck_gemini_service.dart`).
- **Wave 3 (Parallel, after Tasks 2 & 3):**
  - **Task 4:** Concept & A2UI Slides (`slides_01_to_10.dart` — Slides 1–10 matching the finalized HTML reference).
  - **Task 5:** Live Demo & Finale Slides (`slides_11_to_18.dart` — Slides 11–18 with `AI Image Gen` vs `2D Physics + Shader` separation and Fullscreen Realistic 3D Island QR Finale).
- **Wave 4 (Final assembly & verification):**
  - **Task 6:** Deck app + entrypoint (`devfest_deck_app.dart`, `main_deck.dart`), `talk.md` update, full test suite (`test/presentation_deck_test.dart`), `flutter analyze`, `flutter test`, and native `flutter build macos --release`.

---

### Task 1: Dependencies & Minimal Backwards-Compatible Production Hooks

**Files:**
- Modify: `pubspec.yaml:25-75`
- Modify: `lib/catalog.dart:138-215, 1154-1172`
- Modify: `lib/three_d/island/scene_app.dart:76-125, 315-360`
- Modify: `lib/main.dart:128-260, 415-465`
- Test: `test/presentation_hooks_test.dart`

**Interfaces:**
- Consumes: existing `IslandSceneScreen`, `MascotSlipCard`, `_DailyBalanceCard`, `ChatScreen`.
- Produces:
  - `pubspec.yaml` declares `flutter_deck: 0.29.0`, `qr_flutter: ^4.1.0`, and `- assets/slides/`.
  - `lib/catalog.dart`: public `class DailyBalanceCard extends StatefulWidget` + optional `final Future<Uint8List?> Function(BuildContext context)? onCustomSelfiePick;` on `MascotSlipCard`.
  - `lib/three_d/island/scene_app.dart`: optional parameters on `IslandSceneScreen`: `initialQuality`, `initialTimeOfDay`, `presentationMode` (default `false`), `ambientOrbit` (default `false`), `fireworksTrigger`; plus `@visibleForTesting` helpers `resolveInitialIslandQuality(...)` and `shouldAutoCelebrateOnOpen(...)`.
  - `lib/main.dart`: optional parameters on `ChatScreen`: `externalPromptTrigger`, `externalResetTrigger`, `offlineMode` (default `false`).

- [ ] **Step 1: Add `flutter_deck: 0.29.0`, `qr_flutter: ^4.1.0`, and `- assets/slides/` to `pubspec.yaml` and run `pub get`**

Run: `/Users/pikmin/fvm/versions/3.50.1/bin/flutter pub get`  
Expected: Exit code `0`, zero conflicts.

- [ ] **Step 2: Write failing unit/widget tests in `test/presentation_hooks_test.dart`**

Pin Review Focus #4 (`resolveInitialIslandQuality`, `shouldAutoCelebrateOnOpen` suppressing entry auto-fireworks in `presentationMode`, `DailyBalanceCard` public widget + stepper decrement, `MascotSlipCard.onCustomSelfiePick`, and `ChatScreen(offlineMode: true, externalPromptTrigger: ..., externalResetTrigger: ...)`).

- [ ] **Step 3: Run test to verify it fails**

Run: `/Users/pikmin/fvm/versions/3.50.1/bin/flutter test test/presentation_hooks_test.dart`  
Expected: FAIL.

- [ ] **Step 4: Implement minimal hooks in `lib/catalog.dart`, `lib/three_d/island/scene_app.dart`, and `lib/main.dart`**
- [ ] **Step 5: Run analyzer and tests**

Run: `/Users/pikmin/fvm/versions/3.50.1/bin/flutter analyze lib/catalog.dart lib/three_d/island/scene_app.dart lib/main.dart test/presentation_hooks_test.dart && /Users/pikmin/fvm/versions/3.50.1/bin/flutter test test/presentation_hooks_test.dart test/realistic_mode_integration_test.dart test/full_storyline_scenario_test.dart`  
Expected: 0 analyzer issues, all tests PASS.

- [ ] **Step 6: Commit**

```bash
git add pubspec.yaml pubspec.lock lib/catalog.dart lib/three_d/island/scene_app.dart lib/main.dart test/presentation_hooks_test.dart
git commit -m "feat(deck): add flutter_deck 0.29.0, qr_flutter and non-breaking demo hooks"
```

---

### Task 2: Bundle 6 Approved Calm Kawaii Manga Assets (`assets/slides/`)

**Files:**
- Create: `assets/slides/slide_01_hero.png` (copied verbatim from `docs/presentation_preview/img/slide_01_hero.png`)
- Create: `assets/slides/slide_04_foe_vs_hero.png` (copied verbatim from `docs/presentation_preview/img/slide_04_foe_vs_hero.png`)
- Create: `assets/slides/slide_07_a2ui_flow.png` (copied verbatim from `docs/presentation_preview/img/slide_07_a2ui_flow.png`)
- Create: `assets/slides/slide_08_catalog_map.png` (copied verbatim from `docs/presentation_preview/img/slide_08_catalog_map.png`)
- Create: `assets/slides/fallback_sinouk_slip.png` (copied verbatim from `docs/presentation_preview/img/fallback_sinouk_slip.png`)
- Create: `assets/slides/sample_stage_selfie.png` (generated in matching calm non-rainbow Kawaii Manga palette via `image-generator`)

**Interfaces:**
- Produces: 6 verified PNG assets under `assets/slides/` referenced by Tasks 3, 4, and 5.

- [ ] **Step 1: Copy the 5 approved calm Kawaii Manga PNGs from `docs/presentation_preview/img/` into `assets/slides/`**
- [ ] **Step 2: Generate `assets/slides/sample_stage_selfie.png` (1:1 calm Kawaii Manga portrait of a smiling developer holding an iced coffee in warm off-white, cream, sky-blue, sage-green palette — zero rainbow, zero text) and visually verify via `read_file`**
- [ ] **Step 3: Verify all 6 PNGs exist and commit**

```bash
git add assets/slides/
git commit -m "assets(deck): bundle 6 approved calm kawaii manga slide & stage assets"
```

---

### Task 3: Deck Foundation, Official DevFest 2026 Theme, Vector Motifs, Guards & Stage Service

**Files:**
- Create: `lib/presentation/deck_config.dart`
- Create: `lib/presentation/deck_theme.dart`
- Create: `lib/presentation/widgets/devfest_motifs.dart`
- Create: `lib/presentation/widgets/deck_guards.dart`
- Create: `lib/presentation/services/deck_gemini_service.dart`
- Test: `test/presentation_foundation_test.dart`

**Interfaces:**
- Consumes: `flutter_deck: 0.29.0`, `lib/services/gemini_service.dart`, `assets/slides/sample_stage_selfie.png`, `assets/slides/fallback_sinouk_slip.png`.
- Produces:
  - `deck_config.dart`: `kTalkTitle`, `kTalkSubtitle`, `kSpeakerName`, `kSpeakerRole`, `kEventLocation`, `kEventYear`, `kDeckRepoUrl`, `kDeckDefaultOffline`, `DeckStageMode`.
  - `deck_theme.dart`: `DevFestColors` (exact official DevFest 2026 hex constants), `buildDevFestLightTheme()`, `buildDevFestDarkTheme()`, `devFestMonoStyle(...)`.
  - `devfest_motifs.dart`: `DevFestLocationLockup`, `GdgLogoLockup`, `DevFestNotchedCard`, `DevFestPill`, `DevFestButton`, `DevFestThreeDots`, `DevFestMonolineGlobe`, `DevFestMonolineStarburst`, `DevFestMonolineArrow`, `DevFestScallopedFrame`, `DemoStageFrame`, `DevFestSlideNumberPill` (bottom-right `XX / 18` ONLY — zero repeated speaker/event text!).
  - `deck_guards.dart`: `ActiveSlideGpuGate`, `DeckKeyboardGuard`, `DeckRehearsalNotesOverlay`.
  - `deck_gemini_service.dart`: `DeckGeminiMascotService` (8s timeout + offline fallback) and `loadStageSampleSelfieBytes()`.

- [ ] **Step 1: Write failing tests in `test/presentation_foundation_test.dart`**

Pin Review Focus #1 (`DeckKeyboardGuard` blocking `GoNextIntent`/`GoPreviousIntent` while editing text), #2 (`ActiveSlideGpuGate` single-active mount/dispose across slides), #3 (`DeckGeminiMascotService` offline & timeout fallback), exact `DevFestColors` hex palette, and clean rendering of all vector motifs.

- [ ] **Step 2: Run test to verify it fails**
- [ ] **Step 3: Implement the 5 foundation files cleanly**
- [ ] **Step 4: Run analyzer & tests**

Run: `/Users/pikmin/fvm/versions/3.50.1/bin/flutter analyze lib/presentation/ test/presentation_foundation_test.dart && /Users/pikmin/fvm/versions/3.50.1/bin/flutter test test/presentation_foundation_test.dart`  
Expected: 0 issues, all tests PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/presentation/deck_config.dart lib/presentation/deck_theme.dart lib/presentation/widgets/ lib/presentation/services/ test/presentation_foundation_test.dart
git commit -m "feat(deck): add DevFest 2026 theme, vector motifs, GPU/keyboard guards & offline stage service"
```

---

### Task 4: Concept & A2UI Slides (Slides 1–10)

**Files:**
- Create: `lib/presentation/slides/slides_01_to_05.dart`
- Create: `lib/presentation/slides/slides_06_to_10.dart`
- Test: `test/presentation_slides_1_10_test.dart`

**Interfaces:**
- Consumes: Task 3 (`deck_config.dart`, `deck_theme.dart`, `devfest_motifs.dart`), `DailyBalanceCard` (`lib/catalog.dart`), `assets/slides/slide_01_hero.png`, `slide_04_foe_vs_hero.png`, `slide_07_a2ui_flow.png`, `slide_08_catalog_map.png`.
- Produces:
  - `slides_01_to_05.dart`:
    - `TitleSlide` (Slide 1 — `From Text to Pixels & Widgets` / `Practical Flutter + AI with Gemini`, DevFest notched hero card with `slide_01_hero.png`)
    - `MorningPromptSlide` (Slide 2 — clean centered headline + prompt card; NO image, NO bottom pills)
    - `WallOfTextSlide` (Slide 3 — clean split; NO top-left lockup, NO bottom-left buttons, NO `"Interactive Demo"` label; 3 keywords `Text fatigue`, `Hard to scan`, `Zero actions`; clickable stage tab Easter-egg toggle to live `DailyBalanceCard`)
    - `FoeVsHeroSlide` (Slide 4 — `slide_04_foe_vs_hero.png` + Foe vs. Hero comparison cards)
    - `JustAddUiQuoteSlide` (Slide 5 — Pastel Blue `#C3ECF6` DevFest scalloped quote: `“So… just add UI into the chat?”` + `How? →`)
  - `slides_06_to_10.dart`:
    - `FirebaseAiLogicSlide` (Slide 6 — `Connect Gemini Into Our App Using Firebase AI Logic`, 3 keyword pastel cards + properly formatted multi-line Dart `FlutterDeckCodeHighlight`)
    - `GeminiModalitiesSlide` (Slide 7 — 4 modalities grid: **Text** & **Image** highlighted `✨ TODAY'S DEMO`, **Audio** & **Video** muted `ALSO SUPPORTED`, keyword-only)
    - `IntroducingA2uiSlide` (Slide 8 — big 3-panel `slide_07_a2ui_flow.png` + 3 minimal captions `1. JSON Blueprint` · `2. Your UI Catalog` · `3. Native Flutter UI`)
    - `A2uiCatalogMapSlide` (Slide 9 — `slide_08_catalog_map.png` + clean multi-line JSON → `DailyBalanceCard(limit: 500, left: 330)`)
    - `A2uiSafetySlide` (Slide 10 — `Safe by Design`, 3 keyword pastel cards)

- [ ] **Step 1: Write failing widget tests in `test/presentation_slides_1_10_test.dart`**

Assert all 10 slides render at `1280×720` and `1440×900` with zero overflow, non-empty `speakerNotes`, zero top-right `ACT`/`LEVEL` tags, Slide 1 renders exact title `From Text to Pixels & Widgets`, Slide 3 starts showing the dense Chat Wall and toggles to `DailyBalanceCard` on tab tap, and Slide 7 renders all 4 modalities (`Text`, `Image`, `Audio`, `Video`).

- [ ] **Step 2: Run test to verify it fails**
- [ ] **Step 3: Implement `slides_01_to_05.dart` and `slides_06_to_10.dart` matching `docs/presentation_preview/index.html`**
- [ ] **Step 4: Run analyzer & tests**

Run: `/Users/pikmin/fvm/versions/3.50.1/bin/flutter analyze lib/presentation/slides/ test/presentation_slides_1_10_test.dart && /Users/pikmin/fvm/versions/3.50.1/bin/flutter test test/presentation_slides_1_10_test.dart`  
Expected: 0 issues, all tests PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/presentation/slides/slides_01_to_05.dart lib/presentation/slides/slides_06_to_10.dart test/presentation_slides_1_10_test.dart
git commit -m "feat(deck): implement Slides 1-10 matching finalized DevFest 2026 HTML reference"
```

---

### Task 5: Live Demo & Finale Slides (Slides 11–18)

**Files:**
- Create: `lib/presentation/slides/slides_11_to_16.dart`
- Create: `lib/presentation/slides/slides_17_to_18.dart`
- Test: `test/presentation_slides_11_18_test.dart`

**Interfaces:**
- Consumes: Task 3 (`deck_config.dart`, `deck_theme.dart`, `devfest_motifs.dart`, `deck_guards.dart`, `deck_gemini_service.dart`), `CashflowSankeyChart`, `ExpenseBurnRateChart`, `PortfolioAllocationDonut`, `StockSparkline`, `MascotSlipCard`, `HoloRewardLanyardCard`, `Product3DPreviewCard`, `IslandSceneScreen`, `SavingsIslandData`, `IslandQuality`, `ChatScreen`, `qr_flutter`.
- Produces:
  - `slides_11_to_16.dart`:
    - `TextAndChartsSlide` (Slide 11 — keyword-only left pane + 4-tab live widget stage)
    - `AiImageGenSlide` (Slide 12 — **`AI Image Gen`**, keywords `Sinouk Coffee · ฿85` · `Receipt Vision OCR` · `Selfie + Mascot Blend`, `📸 Sample Selfie` & `📁 Finder Photo` buttons, `DeckKeyboardGuard`, live `MascotSlipCard` with `DeckGeminiMascotService` — zero shader pill here!)
    - `PhysicsAndShaderSlide` (Slide 13 — **`2D Physics + Shader`**, keywords `Flame Verlet Rope` · `GLSL Holo Foil` · `Tap → Gold Confetti`, `⚡ Flick` & `🏆 Claim`, scrollable live `HoloRewardLanyardCard`)
    - `RealTime3dSlide` (Slide 14 — **`Real-Time 3D`**, keywords `Nimbus One` · `PBR + HDR` · `360° Native Orbit`, `ActiveSlideGpuGate(14)` + live `Product3DPreviewCard`)
    - `LivingWorld3dSlide` (Slide 15 — **`3D Living World`**, keywords `Phuket · ฿12k / ฿20k` · `CC0 PBR + AgX LUT` · `>75% → ฿X Fireworks`, `⛶ Expand Fullscreen` toggle, `ActiveSlideGpuGate(15)` + `IslandSceneScreen(initialQuality: IslandQuality.normal, showBackButton: false)`)
    - `OneAppChatSlide` (Slide 16 — **`One App`**, `One Chat · Every Widget`, 7 one-click stage chips + `↺ Reset Chat`, `ActiveSlideGpuGate(16)` + `DeckKeyboardGuard` + live `ChatScreen`)
  - `slides_17_to_18.dart`:
    - `ImaginationSummarySlide` (Slide 17 — Pastel Pink `#F8D8D8` DevFest scalloped statement template)
    - `ClosingIslandQrSlide` (Slide 18 — Fullscreen `ActiveSlideGpuGate(18)` + live `IslandSceneScreen(initialQuality: IslandQuality.superUltraRealistic, initialTimeOfDay: 17.4, presentationMode: true, ambientOrbit: true, fireworksTrigger: _fireworksTrigger, showBackButton: false)` + floating bottom-left DevFest 2026 QR Card with `QrImageView(data: kDeckRepoUrl)` + **`🎆 Encore Fireworks`**)
  - All 3D-hosting slides accept `@visibleForTesting WidgetBuilder? gpuChildOverride` so headless tests verify layout, toggles, QR rendering, and `fireworksTrigger` cleanly without Impeller GPU.

- [ ] **Step 1: Write failing widget tests in `test/presentation_slides_11_18_test.dart`**

Assert Slides 11–18 render cleanly at `1280×720` and `1440×900` with zero overflow, Slide 11 switches across all 4 chart tabs, Slide 12 shows `AI Image Gen` without `holo_foil.glsl` pill and loads sample selfie cleanly, Slide 13 shows `2D Physics + Shader` with `holo_foil.glsl` pill, Slide 15 toggles fullscreen cleanly, Slide 16 fires prompt/reset notifiers, and Slide 18 renders `QrImageView` encoding `kDeckRepoUrl` and increments `fireworksTrigger` on **`🎆 Encore Fireworks`**.

- [ ] **Step 2: Run test to verify it fails**
- [ ] **Step 3: Implement `slides_11_to_16.dart` and `slides_17_to_18.dart`**
- [ ] **Step 4: Run analyzer & tests**

Run: `/Users/pikmin/fvm/versions/3.50.1/bin/flutter analyze lib/presentation/slides/ test/presentation_slides_11_18_test.dart && /Users/pikmin/fvm/versions/3.50.1/bin/flutter test test/presentation_slides_11_18_test.dart`  
Expected: 0 issues, all tests PASS.

- [ ] **Step 5: Commit**

```bash
git add lib/presentation/slides/slides_11_to_16.dart lib/presentation/slides/slides_17_to_18.dart test/presentation_slides_11_18_test.dart
git commit -m "feat(deck): implement Slides 11-18 live demos & fullscreen Realistic 3D island finale"
```

---

### Task 6: Deck Entrypoint, Full 18-Slide Integration Tests, `talk.md` Update & Native macOS Release Build

**Files:**
- Create: `lib/presentation/devfest_deck_app.dart`
- Create: `lib/presentation/main_deck.dart`
- Modify: `talk.md`
- Test: `test/presentation_deck_test.dart`

**Interfaces:**
- Consumes: All 18 slides from Tasks 4 & 5, Task 3 foundation, `firebase_options.dart`.
- Produces:
  - `DevFestDeckApp({super.key, this.initialOffline, this.gpuOverrideForTest})` mounting all 18 slides in `FlutterDeckApp` with Light DevFest 2026 default theme, Dark toggle, speaker info, and `DeckRehearsalNotesOverlay`.
  - `lib/presentation/main_deck.dart`: resilient Firebase + App Check startup + `runApp(const DevFestDeckApp())`.
  - Refreshed `talk.md`: exact 18-slide 30-minute stage cheat sheet + macOS `--release` & offline launch commands + reference link to `docs/presentation_preview/index.html`.

- [ ] **Step 1: Write failing end-to-end test in `test/presentation_deck_test.dart`**

Pin Review Focus #5: mount `DevFestDeckApp` with exactly **18 slides**, assert Light default theme (`DevFestColors.offWhite`), step through Slides 1 → 18 at `1280×720` and `1440×900` asserting zero layout overflow, non-empty `speakerNotes` on all 18 slides, and `N`-key toggling rehearsal notes overlay.

- [ ] **Step 2: Run test to verify it fails**
- [ ] **Step 3: Implement `devfest_deck_app.dart`, `main_deck.dart`, and update `talk.md`**
- [ ] **Step 4: Run full analyzer, full test suite, and native macOS `--release` build**

Run:
1. `/Users/pikmin/fvm/versions/3.50.1/bin/flutter analyze` — Expected: `No issues found!`
2. `/Users/pikmin/fvm/versions/3.50.1/bin/flutter test` — Expected: **100% tests pass** (all 99 existing + all new deck tests).
3. `/Users/pikmin/fvm/versions/3.50.1/bin/flutter build macos --release -t lib/presentation/main_deck.dart` — Expected: exit code `0`, native macOS release `.app` built cleanly.

- [ ] **Step 5: Commit**

```bash
git add lib/presentation/devfest_deck_app.dart lib/presentation/main_deck.dart talk.md test/presentation_deck_test.dart
git commit -m "feat(deck): assemble 18-slide DevFest Vientiane flutter_deck app & update talk.md"
```

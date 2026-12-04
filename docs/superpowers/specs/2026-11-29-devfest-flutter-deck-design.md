# DevFest Vientiane Interactive Flutter Deck — Design Specification

**Date:** 2026-11-29  
**Event:** GDG DevFest Vientiane 2026  
**Talk Title:** **From Text to Pixels & Widgets: Practical Flutter + AI with Gemini**  
**Speaker:** Amorn Apichattanakul (`Flutter GDE @ KBTG`)  
**Target Duration:** 30 minutes presentation + up to 10 minutes Q&A / buffer (40 minutes max)  
**Target Platform:** Single-window native macOS desktop (`--release` on conference projector via Apple Silicon Metal), also runnable on iPad/desktop.  
**Visual Reference Prototype:** [docs/presentation_preview/index.html](file:///Users/pikmin/Documents/flutter_genui_mascot/docs/presentation_preview/index.html) (18-slide interactive HTML5 reference + approved calm Kawaii Manga PNG artworks in [docs/presentation_preview/img/](file:///Users/pikmin/Documents/flutter_genui_mascot/docs/presentation_preview/img/)).

---

## 1. Intent & Why

Build a stage-ready, ultra-clean, keyword-first **18-slide interactive `flutter_deck`** presentation directly inside `/Users/pikmin/Documents/flutter_genui_mascot` for a beginner-friendly GDG DevFest Vientiane audience.

The narrative flows in a crisp problem-first arc:
1. Start with familiar **plain prompting** (`"How much daily balance do I have left for dinner?"`).
2. Immediately show the **"Wall of Text"** chat problem live (`Slide 3`) and its **Foe vs. Hero** visual contrast (`Slide 4`), followed by the punchy conversational transition **`“So… just add UI into the chat? How? →”`** (`Slide 5`).
3. Teach the practical foundation cleanly: connect Gemini safely via **Firebase AI Logic** (`Slide 6`, zero client API keys via App Check) and survey Gemini's 4 modalities (**Text, Image, Audio, Video** — highlighting **Text & Image** used today, `Slide 7`).
4. Demystify **A2UI v1.0** across two breathable visual slides (`Slide 8`: 3-panel blueprint flow; `Slide 9`: JSON → Flutter widget catalog puzzle mapping) and 3 production safety rules (`Slide 10`).
5. Escalate live inside the slides across Flutter's full rendering spectrum — **Text & Charts (`Slide 11`) → AI Image Gen (`Slide 12`) → 2D Physics + GLSL Shader (`Slide 13`) → Real-Time 3D Product (`Slide 14`) → Realistic 3D Living World (`Slide 15`) → One Unified Chat App (`Slide 16`)** — finishing with a crisp takeaway (`Slide 17`) and a breathtaking **fullscreen live golden-hour Realistic 3D Island Q&A closing slide (`Slide 18`)**.

---

## 2. Goals, Non-Goals & Anti-Goals

### Goals
- **Hybrid Rhythm:** Alternate airy full-screen DevFest 2026 visual/editorial slides with split-screen live interactive demo slides (left = keyword bullets + tech pills; right = real live widget) and a fullscreen live 3D Realistic Island closing slide.
- **Official DevFest 2026 Bright-Projector Aesthetic:** Default to the official DevFest 2026 **Off White `#F0F0F0`** + **Black 02 `#1E1E1E`** high-contrast light canvas with restrained DevFest Pastel fills (`#C3ECF6`, `#CCF6C5`, `#FFE7A5`, `#F8D8D8`) so every slide reads effortlessly in a bright room on a projector, while keeping `flutter_deck`'s built-in Light/Dark toggle available.
- **Ultra-Minimal Slide Chrome & Keyword-Only Copy:**
  - **No repeated speaker/event footer** (`GDG DevFest Vientiane · Amorn Apichattanakul`) on every slide — bottom-right shows **only** a clean minimal slide number pill (`02 / 18` … `17 / 18`, hidden on Slide 1 & Slide 18).
  - **No top-right category tags** (`ACT 1`, `LEVEL 2`, etc.) anywhere.
  - **Keywords only** on concept & live-demo slides (zero prose paragraphs, zero redundant subtitles).
- **Restrained Calm Kawaii Manga Art:** Use **only 4 high-impact slide illustrations** (+ 1 offline Sinouk Coffee slip artwork) in a **calm, non-rainbow Japanese Kawaii Manga** editorial palette (warm off-white, charcoal ink, soft sky blue, warm cream-yellow, sage green — zero rainbow gradients, zero neon pink), reusing the exact approved artworks in `docs/presentation_preview/img/`.
- **Zero-Switch Live Demos:** Embed the repo's real production widgets (`DailyBalanceCard`, `CashflowSankeyChart`, `ExpenseBurnRateChart`, `PortfolioAllocationDonut`, `StockSparkline`, `MascotSlipCard`, `HoloRewardLanyardCard`, `Product3DPreviewCard`, `IslandSceneScreen`, `ChatScreen`) directly inside slides.
- **100% Stage-Safe Offline & Online:** Live Firebase AI Logic (`gemini-4-hydrogen` / `gemini-nano-banana-2.1`) with an 8-second timeout, bundled offline fallback slip, and an explicit **Online / Offline** stage toggle (`--dart-define=DECK_OFFLINE=true`).
- **Zero Impact on Mobile App:** Keep `lib/main.dart` untouched by launching via a dedicated entrypoint (`lib/presentation/main_deck.dart`).

### Non-Goals
- Do **not** build a multi-window or WebSocket-synced Presenter View server on macOS (single-window native macOS only).
- Do **not** add native macOS webcam plugins (`camera_macos`) or macOS camera entitlements — use one-click **Sample Selfie** + macOS **Finder Photo** picker on Slide 12.
- Do **not** migrate the existing app away from `package:flutter/material.dart`.

### Anti-Goals (Failure Conditions)
- **Rainbow/neon visual overload** or illustrations crammed onto every opening slide.
- **Cluttered slide chrome** (repeated footers, top-right `ACT`/`LEVEL` pills, or prose paragraphs).
- **Unformatted single-line code blocks** (all Dart & JSON snippets must use proper multi-line `dart format` / JSON indentation).
- **Overlapping `SceneView` 3D canvases across slide transitions** leaking GPU textures or dropping FPS.
- **Keyboard shortcut collisions** when typing inside interactive demos (`Slide 12`, `Slide 16`).

---

## 3. Architecture & Technical Decisions

### 3.1 Entrypoint & Package Dependencies
- **Dedicated Entrypoint:** `lib/presentation/main_deck.dart`
  - Stage launch:
    ```bash
    /Users/pikmin/fvm/versions/3.50.1/bin/flutter run -t lib/presentation/main_deck.dart -d macos --release
    ```
  - Offline stage launch:
    ```bash
    /Users/pikmin/fvm/versions/3.50.1/bin/flutter run -t lib/presentation/main_deck.dart -d macos --release --dart-define=DECK_OFFLINE=true
    ```
- **Pinned Dependencies:**
  - **`flutter_deck: 0.29.0`** (pinned specifically for native `package:flutter/material.dart` compatibility; avoids `0.30.0`'s breaking `material_ui` split).
  - **`qr_flutter: ^4.1.0`** for crisp vector QR rendering on Slide 18.
- **Centralized Deck Config (`lib/presentation/deck_config.dart`):**
  - `kTalkTitle = 'From Text to Pixels & Widgets'`
  - `kTalkSubtitle = 'Practical Flutter + AI with Gemini'`
  - `kSpeakerName = 'Amorn Apichattanakul'`
  - `kSpeakerRole = 'Flutter GDE @ KBTG'`
  - `kEventLocation = 'Vientiane'`
  - `kEventYear = '2026'`
  - `kDeckRepoUrl = 'https://github.com/amorn/flutter_genui_mascot'` *(single constant with `// TODO: replace with final GitHub repo URL before stage`)*
  - `kDeckDefaultOffline = bool.fromEnvironment('DECK_OFFLINE', defaultValue: false)`

### 3.2 Visual Design System — Official DevFest 2026 Brand Guide (`lib/presentation/deck_theme.dart`)
- **Official DevFest 2026 Color Palette (`DevFestColors` — Restrained Pastel Bias):**
  - Canvas & Ink: Off White `#F0F0F0`, Pure White `#FFFFFF`, Black 02 `#1E1E1E` (`1.5–2px` borders & ink).
  - Core Google Accents: Blue 500 `#4285F4`, Green 500 `#34A853`, Yellow 600 `#F9AB00`, Red 500 `#EA4335`.
  - Soft Pastels (primary button, card, and section-slide fills — calmer than neon halftones): Pastel Blue `#C3ECF6`, Pastel Green `#CCF6C5`, Pastel Yellow `#FFE7A5`, Pastel Red `#F8D8D8`.
  - Halftones (sparingly for subtle dots/code highlight syntax only): `#57CAFF`, `#5CDB6D`, `#FFD427`, `#FF7DAF`.
  - Live Demo Dark Stage Bezel: Obsidian `#0D1117` framed in `2.5px #1E1E1E` border with a pastel DevFest folder-tab header.
- **Typography Pairing:**
  - Bold geometric sans headlines (`40–56 pt`, `#1E1E1E`, tight tracking) paired with crisp **Monospace** (`SF Mono` / `JetBrains Mono` / `Menlo`) for subheads, speaker info, code blocks, and pills.
- **Official Vector Motifs (`lib/presentation/widgets/devfest_motifs.dart`):**
  - `DevFestLocationLockup` (`{ DevFest [Vientiane] }` colored curly braces + pill), `GdgLogoLockup` (4-color outlined `<> Google Developer Groups`), `DevFestNotchedCard` (bottom-right folder notch cradling GDG logo), `DevFestScallopedFrame` (`( ( (` / `) ) )` for Slides 5 & 17), `DevFestMonolineGlobe`, `DevFestMonolineStarburst`, `DevFestMonolineArrow`, `DevFestThreeDots`, `DemoStageFrame`, and minimal `DevFestSlideNumberPill` (`02 / 18` … `17 / 18` ONLY, zero repeated event/speaker footer).
- **Dark Theme Override:** Preserved via `flutter_deck`'s built-in theme toggle (`#1E1E1E` canvas, `#F0F0F0` ink/strokes).

### 3.3 Core Engineering Safeguards
1. **Cross-Slide Single-GPU Gate (`ActiveSlideGpuGate`):** Slides hosting `flutter_scene` (`SceneView`) — **Slide 14 (3D Headphones)**, **Slide 15 (3D Savings Island)**, **Slide 16 (Live Chat App)**, and **Slide 18 (Fullscreen Realistic 3D Island Closing)** — wrap their 3D view in `ActiveSlideGpuGate(slideNumber: ...)` listening to `context.flutterDeck.router` so **at most one slide mounts GPU 3D at any instant**.
2. **Keyboard Focus Guard (`DeckKeyboardGuard`):** Intercepts `GoNextIntent` and `GoPreviousIntent` whenever an `EditableText` descendant has focus so typing inside Slide 12 or Slide 16 never accidentally flips slides.
3. **Hidden Rehearsal Notes (`DeckRehearsalNotesOverlay`):** `N`-key toggleable bottom rehearsal drawer displaying `speakerNotes` + `Live AI / Offline Safe` toggle (off by default on stage; ignored when editing text).
4. **Stage-Safe Offline Service (`DeckGeminiMascotService`):** 8-second timeout on live Firebase AI calls, `DeckStageMode.isOffline` switch, and automatic fallback to `assets/slides/fallback_sinouk_slip.png` + `assets/slides/sample_stage_selfie.png`.

### 3.4 Minimal Non-Breaking Extensions to Existing Code
1. **`lib/catalog.dart`:** Expose `_DailyBalanceCard` publicly as `DailyBalanceCard`; add optional `onCustomSelfiePick` callback on `MascotSlipCard` (macOS opens Finder gallery via `image_picker`, keeping mobile `SelfieCameraPage` intact).
2. **`lib/three_d/island/scene_app.dart` (`IslandSceneScreen`):** Add strictly optional backwards-compatible params: `initialQuality`, `initialTimeOfDay`, `presentationMode` (hides HUD & suppresses arrival auto-fireworks), `ambientOrbit`, `fireworksTrigger`.
3. **`lib/main.dart` (`ChatScreen`):** Add strictly optional `externalPromptTrigger`, `externalResetTrigger`, and `offlineMode`.
4. **`pubspec.yaml`:** Add `flutter_deck: 0.29.0`, `qr_flutter: ^4.1.0`, and `- assets/slides/`.

---

## 4. Approved Calm Kawaii Manga Assets (`assets/slides/`)

Copy the **5 already-approved calm Kawaii Manga PNGs** directly from [docs/presentation_preview/img/](file:///Users/pikmin/Documents/flutter_genui_mascot/docs/presentation_preview/img/) into `assets/slides/` (guaranteeing 100% visual parity with the approved HTML prototype) and add 1 matching square `sample_stage_selfie.png`:

| Asset Path | Used On | Source / Subject |
| --- | --- | --- |
| `assets/slides/slide_01_hero.png` | Slide 1 (Title) | Approved calm Kawaii Manga Dash + amber flame + white/sky-blue AI bot on cream-sand tropical island (zero rainbow). |
| `assets/slides/slide_04_foe_vs_hero.png` | Slide 4 (Foe vs. Hero) | Approved two-panel calm Kawaii Manga comparison: monochrome exhausted dev over wall of text vs. smiling dev + AI bot + clean donut chart phone. |
| `assets/slides/slide_07_a2ui_flow.png` | Slide 8 (Introducing A2UI) | Approved 3-panel calm Kawaii Manga strip: AI bot drawing `{ }` scroll → sage-green 4-widget cabinet → smartphone donut chart. |
| `assets/slides/slide_08_catalog_map.png` | Slide 9 (Catalog Mapping) | Approved calm Kawaii Manga puzzle diagram: AI bot handing `{ }` piece to Dash slotting into 2×2 Flutter widget grid (gauge, chart, camera, mini 3D island). |
| `assets/slides/fallback_sinouk_slip.png` | Slide 12 (Offline Slip) | Approved warm coffee-shop Kawaii Manga postcard of developer + sky-blue Dash bird with two iced lattes framed by sage monstera leaves. |
| `assets/slides/sample_stage_selfie.png` | Slide 12 (1-Click Selfie) | Matching calm-palette square portrait of smiling developer with iced coffee for 1-click macOS demo. |

---

## 5. Complete 18-Slide Storyline Blueprint (Finalized From HTML Prototype)

*Chrome rules across all 18 slides: **zero** top-right category/ACT/LEVEL tags; **zero** repeated event/speaker footers; bottom-right shows **only** minimal `XX / 18` pill on Slides 2–17 (hidden on Slide 1 & Slide 18); **keyword-only** copy.*

| # | Slide Title | Layout & Visual | Interactive / Stage Beat | Time |
| --- | --- | --- | --- | --- |
| **01** | **From Text to Pixels & Widgets** | Official DevFest 2026 Title Template (`#F0F0F0`, `{ DevFest [Vientiane] } → Globe`, `( 2026 )`, subtitle `Practical Flutter + AI with Gemini`, `Amorn Apichattanakul · Flutter GDE @ KBTG`, right notched frame with `slide_01_hero.png` + GDG notch). | Opening hook. | 1.0 min |
| **02** | **Everything Starts with a Prompt** | Clean centered DevFest typography on `#F0F0F0` + oversized rounded prompt card (`“How much daily balance do I have left for dinner?”`). **No image, no bottom pills.** | Introduce morning finance prompt. | 1.0 min |
| **03** | **The “Wall of Text”** | Clean split slide (**no** top-left lockup, **no** bottom-left buttons, **no** `"Interactive Demo"` label). Left: 3 keywords (`Text fatigue` · `Hard to scan` · `Zero actions`). Right: `DemoStageFrame` showing dense 260-word chat wall *(clicking the top folder tab optionally toggles live `DailyBalanceCard`)*. | Let audience feel mobile text fatigue. | 2.0 min |
| **04** | **Wall of Text vs. Interactive Native UI** | Top lockup + headline; center `slide_04_foe_vs_hero.png`; bottom 2 aligned cards: **The Foe · Traditional Text AI** (`Passive UX · High cognitive load · Hard to take action`) vs. **The Hero · Agentic Visual UI** (`Active UX · Dynamic UI widgets · Instant comprehension`). | Visual contrast punch. | 1.25 min |
| **05** | **“So… just add UI into the chat? How? →”** | Official DevFest 2026 **Pastel Blue `#C3ECF6`** Scalloped Statement Template (`( ( (` / `) ) )` brackets, giant quote + `How? →` pill, right blue lockup + 8-point starburst + 3 blue dots). | Dramatic conversational pause. | 0.5 min |
| **06** | **Connect Gemini Into Our App Using Firebase AI Logic** | Left: 3 keyword pastel cards (`🛡️ Zero Client API Keys / Firebase App Check`, `🧠 Gemini Models / Multimodal SDK`, `📱 Cross-Platform / iOS · Android · macOS · Web`). Right: large properly formatted multi-line Dart snippet (`FirebaseAI.googleAI().generativeModel(...)`). | Show beginner-safe Gemini setup. | 2.0 min |
| **07** | **What Gemini Can Do** | Clean 2×2 modalities grid: **Text** (`Chat · Reasoning · JSON`) & **Image** (`Vision OCR · Art Generation`) highlighted bold with `✨ TODAY'S DEMO`; **Audio** (`Speech · Live Voice`) & **Video** (`Video Understanding`) muted/dashed as `ALSO SUPPORTED`. | Frame multimodal scope cleanly. | 1.25 min |
| **08** | **Beyond Text: Introducing A2UI** | Big breathable 3-panel calm Kawaii Manga flow (`slide_07_a2ui_flow.png`) + 3 minimal captions aligned underneath (`1. JSON Blueprint` · `2. Your UI Catalog` · `3. Native Flutter UI`). | High-level A2UI mental model. | 1.25 min |
| **09** | **How A2UI Connects AI to Your Widgets** | Left: calm Kawaii Manga catalog puzzle (`slide_08_catalog_map.png`). Right: clean multi-line 5-line JSON (`DailyBalanceWidget`) → arrow (`↓ matches your catalog ↓`) → `DailyBalanceCard(limit: 500, left: 330)`. | Concrete JSON-to-Widget "aha!". | 1.25 min |
| **10** | **Safe by Design** | 3 DevFest pastel cards, keyword-only: `{ } No Code Execution · JSON data only`, `[ ] No Iframes · 100% Native UI`, `<> Cross-Platform · Flutter · Web · Mobile`. | Enterprise/banking confidence. | 1.0 min |
| **11** | **Text & Charts** *(Live Demo)* | Left keywords: `Plain Text` · `Cashflow Sankey` · `Burn-Rate Scrub` · `Stock Donut` (`A2UI v1.0`, `CustomPainter`). Right: 4-tab live widget stage (`Text`, `CashflowSankeyChart`, `ExpenseBurnRateChart`, `PortfolioAllocationDonut` + `StockSparkline`). | Click Sankey, scrub Burn-Rate, tap Donut. | 2.75 min |
| **12** | **AI Image Gen** *(Live Demo)* | Left keywords: `Sinouk Coffee · ฿85` · `Receipt Vision OCR` · `Selfie + Mascot Blend` (`gemini-nano-banana-2.1`, `Multimodal Vision`) + `📸 Sample Selfie` & `📁 Finder Photo` buttons. Right: live `MascotSlipCard` (`DeckKeyboardGuard`, `DeckGeminiMascotService`). *(Distinct from Slide 13 — no shader pill here!)* | Blend custom Sinouk Coffee slip live! | 2.75 min |
| **13** | **2D Physics + Shader** *(Live Demo)* | Left keywords: `Flame Verlet Rope` · `GLSL Holo Foil` · `Tap → Gold Confetti` (`Flame 2D`, `holo_foil.glsl`) + `⚡ Flick` & `🏆 Claim` buttons. Right: scrollable live `HoloRewardLanyardCard`. | Scroll/flick badge + tap for gold confetti! | 2.25 min |
| **14** | **Real-Time 3D** *(Live Demo)* | Left keywords: `Nimbus One` · `PBR + HDR` · `360° Native Orbit` (`Flutter GPU`, `flutter_scene`). Right: `ActiveSlideGpuGate(14)` + live `Product3DPreviewCard`. | Orbit 3D headphones natively. | 2.0 min |
| **15** | **3D Living World** *(Live Demo)* | Left keywords: `Phuket · ฿12k / ฿20k` · `CC0 PBR + AgX LUT` · `>75% → ฿X Fireworks` (`.fmat Shaders`, `InstancedMesh`) + `⛶ Expand Fullscreen`. Right: `ActiveSlideGpuGate(15)` + `IslandSceneScreen(initialQuality: IslandQuality.normal, showBackButton: false)`. | Expand fullscreen, flip `Normal → Ultra → Super → 🌅 Realistic`, drag `>75%` for Sky Bomb! | 3.0 min |
| **16** | **One App** *(Live Full Chat)* | Left: **One App** · `One Chat · Every Widget` + 7 one-click stage prompt chips + `↺ Reset Chat`. Right: `ActiveSlideGpuGate(16)` + `DeckKeyboardGuard` + live `ChatScreen` inside phone frame. | Show all widgets live in one chat. | 1.5 min |
| **17** | **Up to Your Imagination** | Official DevFest 2026 **Pastel Pink `#F8D8D8`** Scalloped Statement Template: **You Own the Catalog. AI Orchestrates the Experience.** + pipeline pills + 3 short takeaways. | Clean 3-point closing summary. | 1.25 min |
| **18** | **Thank You & Q&A** *(Fullscreen Live 3D)* | Fullscreen `ActiveSlideGpuGate(18)` + live `IslandSceneScreen(initialQuality: IslandQuality.superUltraRealistic, initialTimeOfDay: 17.4, presentationMode: true, ambientOrbit: true, fireworksTrigger: ...)` at `100%` (`฿20,000`) + bottom-left DevFest 2026 QR Card (`Amorn Apichattanakul · Flutter GDE @ KBTG`, `QrImageView(data: kDeckRepoUrl)`) + **`🎆 Encore Fireworks`**. | Fire fireworks on applause; keep alive for 10-min Q&A! | 1.0 min + Q&A |

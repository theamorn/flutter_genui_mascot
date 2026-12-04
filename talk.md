# From Text to Pixels & Widgets: Practical Flutter + AI with Gemini

**Event:** GDG DevFest Vientiane 2026  
**Speaker:** Amorn Apichattanakul (`Flutter GDE @ KBTG`)  
**Duration:** 30 minutes presentation + up to 10 minutes Q&A / buffer (40 minutes max)  
**Interactive Flutter Deck Entrypoint:** `lib/presentation/main_deck.dart` (`flutter_deck: 0.29.0`)  
**Approved HTML5 Visual Reference:** `docs/presentation_preview/index.html`

---

## Stage Launch & macOS Build Commands

Use Flutter `3.50.1` (via FVM or PATH):

1. **Stage Launch (Native macOS `--release`, Live AI + Offline Fallback):**
   ```bash
   flutter run -t lib/presentation/main_deck.dart -d macos --release --dart-define-from-file=.env.local.json
   ```

2. **Guaranteed Offline Stage Launch (Captive-Portal / Zero Wi-Fi):**
   ```bash
   flutter run -t lib/presentation/main_deck.dart -d macos --release --dart-define=DECK_OFFLINE=true
   ```

3. **Build Standalone macOS Release `.app` Bundle:**
   ```bash
   flutter build macos --release -t lib/presentation/main_deck.dart --dart-define-from-file=.env.local.json
   ```

4. **Existing Mobile Demo App (Untouched):**
   ```bash
   flutter run -t lib/main.dart --dart-define-from-file=.env.local.json
   ```

---

## Stage Keyboard Shortcuts & Safety Controls

| Shortcut | Action |
| --- | --- |
| `→` / `Space` / `PageDown` | Next slide *(automatically guarded when typing inside Slide 12 or Slide 16)* |
| `←` / `PageUp` | Previous slide *(automatically guarded when typing)* |
| `N` | Toggle hidden **Rehearsal Notes + Live AI / Offline Safe** drawer (`Esc` closes) |
| `.` (Period) | Open `flutter_deck` slide navigation drawer |
| `M` | Toggle live whiteboard marker |
| Bottom-right toolbar | Switch **Light** (default bright-projector `#F0F0F0`) / **Dark** theme or fullscreen |

**Pre-Stage Repo URL Swap:** Update `kDeckRepoUrl` in `lib/presentation/deck_config.dart` before stage so Slide 18's live vector QR code points to the final public repository.

---

## 18-Slide 30-Minute Stage Cheat Sheet

| # | Time | Slide Title | Live Stage Beat / Interaction |
| --- | --- | --- | --- |
| **01** | `0:00–1:00` | **From Text to Pixels & Widgets** | Opening hook: show of hands who uses Gemini/ChatGPT daily. |
| **02** | `1:00–2:30` | **Everything Starts with a Prompt** | Introduce Bank's day & plain prompt: *“How much daily balance do I have left for dinner?”* |
| **03** | `2:30–4:30` | **The “Wall of Text”** | Let audience feel dense mobile text fatigue. **Click the top folder tab** to flip live to `DailyBalanceCard` and tap `−` on the stepper! |
| **04** | `4:30–5:45` | **Wall of Text vs. Interactive Native UI** | Contrast **The Foe** (passive UX) vs. **The Hero** (agentic native widgets). |
| **05** | `5:45–6:15` | **“So… just add UI into the chat? How? →”** | Dramatic 3-second conversational pause before teaching the architecture. |
| **06** | `6:15–7:30` | **Beyond Text: Introducing A2UI** | Walk left-to-right across the 3-panel visual: `1. JSON Blueprint → 2. Your UI Catalog → 3. Native Flutter UI`. |
| **07** | `7:30–8:45` | **How A2UI Connects AI to Your Widgets** | Show the concrete 4-line JSON payload mapping straight to `DailyBalanceCard(limit: 500, left: 330)` (both code blocks are highlight-selectable!). |
| **08** | `8:45–9:45` | **Safe by Design** | Banking/enterprise pitch: No Code Execution, No Iframes, Cross-Platform native widgets. |
| **09** | `9:45–11:30` | **Connect Gemini Using Firebase AI Logic** | Walk through & highlight the selectable Dart snippet (`FirebaseAI.googleAI().generativeModel(...)`) + zero client API keys via App Check. |
| **10** | `11:30–12:45` | **What Gemini Can Do** | Frame all 4 modalities (**Text** & **Image** highlighted for today; Audio & Video also supported) leading straight into Live Demos. |
| **11** | `12:45–15:30` | **Text & Charts** *(Live Demo)* | Start on `💬 Text` (no forced widget), then switch to live `🌊 Sankey` (tap **Savings**), `📈 Burn-Rate` (scrub days), and `🍩 Donut` (tap **GOOG / AAPL**). |
| **12** | `15:30–18:15` | **AI Image Gen** *(Live Demo)* | Shout out **Sinouk Coffee**! Click **`📸 Sample Selfie`** (or **`📁 Finder Photo`** on macOS) and tap **`GENERATE MASCOT SLIP`** (`gemini-nano-banana-2.1`, 8s auto-fallback to bundled Kawaii Manga slip). |
| **13** | `18:15–20:30` | **2D Physics + Shader** *(Live Demo)* | Show live Flame 2D Verlet spring lanyard + `holo_foil.glsl`: scroll, hit **`⚡ Flick`**, then click **`🏆 Claim`** (or tap the badge) for the rainbow → gold flip + confetti! |
| **14** | `20:30–22:30` | **Real-Time 3D** *(Live Demo)* | Orbit the live `flutter_scene` **Nimbus One Studio** headphones 360° natively on Metal GPU — zero WebGL iframe! |
| **15** | `22:30–25:30` | **3D Living World** *(Live Demo)* | Click **`⛶ Expand Fullscreen`**, flip **`Normal → Ultra → Super → 🌅 Realistic`** live, then drag Phuket Trip past **`75%`** for golden sunset + Sky Bomb & `฿X` 3D Fireworks! |
| **16** | `25:30–27:00` | **One App** *(Live Full Chat)* | Tap any of the 7 stage prompt chips (or type live — keyboard guard protects slide nav!) to prove every widget lives in one A2UI chat app. |
| **17** | `27:00–28:30` | **Up to Your Imagination** | 3 beginner takeaways: Firebase AI Logic + App Check, A2UI JSON blueprints, and Flutter's limitless rendering canvas. |
| **18** | `28:30–30:00 + Q&A` | **Thank You & Q&A** *(Fullscreen Realistic 3D)* | Hit **`🎆 Encore Fireworks (฿20,000)`** on your closing line and leave the living golden-hour Realistic 3D island running throughout Q&A while attendees scan the QR code. |

---

## Tech Stack Highlights

- **Flutter `3.50.1` (FVM)** with **Impeller + Flutter GPU** enabled on Apple Silicon Metal
- **Presentation Framework:** `flutter_deck: 0.29.0` + `qr_flutter: ^4.1.0` with Official DevFest 2026 Bright-Projector theme
- **A2UI v1.0:** `a2ui_flutter: ^0.5.0`, `a2ui_core: ^0.9.0`, `a2ui_agent: ^0.5.0`
- **Firebase AI Logic (`firebase_ai: ^5.1.0`):** `gemini-4-hydrogen` (Chat & Vision OCR) + `gemini-nano-banana-2.1` (Mascot E-Slip Generation)
- **Real-Time 3D (`flutter_scene: ^0.24.6`):** CC0 PBR + AgX LUT, live cloth banners, GPU shockwaves, `InstancedMesh` 3D fireworks
- **2D Physics & Custom Shaders:** `flame: ^1.38.2` Verlet spring lanyard + `shaders/holo_foil.glsl` + custom-painted interactive data charts

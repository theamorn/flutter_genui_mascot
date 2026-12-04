# HUD // Flutter GenUI × AI Mascot Generator (DevFest Vientiane Demo)

This project combines [`flutter_genui`](https://github.com/theamorn/flutter_genui) and [`ai_mascot`](https://github.com/theamorn/ai_mascot) into a single end-to-end conversational Flutter + AI demo built on **FVM Flutter `3.50.1`** with:
- `firebase_core: ^5.1.0`, `firebase_ai: ^5.1.0`, & `firebase_app_check: ^0.5.1` (Firebase AI Logic + Grounding with Google Search)
- `a2ui_flutter: ^0.5.0`, `a2ui_core: ^0.9.0`, `a2ui_agent: ^0.5.0`, & `json_schema_builder: ^0.1.7` (A2UI v1.0 Generative UI)
- `flutter_scene: ^0.24.6` (Flutter GPU 3D), `flame: ^1.38.2` (2D physics + GLSL shader), & `flutter_deck: 0.29.0` (18-slide interactive presentation)
- `camera: ^0.12.2`, `image_picker: ^1.2.4`, `image_gallery_saver_plus: ^5.1.1`

---

## 🎯 End-to-End Demo Story (40-Min DevFest Vientiane Session)

1. **Step 1 — Scan a Payment Slip (AI as Eyes):**
   - Tap the **📷 camera button** in the chat bar (or the **`Scan Slip Photo`** quick chip) to take a photo of a payment slip/receipt (or pick one from the gallery).
   - Or type directly in chat: *"Spent 85 Baht at Sinouk Coffee on iced latte, generate my slip"*.
   - **Under the hood:** [`GeminiMascotService.extractReceiptFromImage`](lib/services/gemini_service.dart) sends the image to `gemini-4-hydrogen` via `firebase_ai` to extract `shopName`, `amount`, and guess the expense `category` (`Food`, `Coffee`, `Travel`, `Shopping`, etc.).

2. **Step 2 — Generative UI Renders `MascotSlipWidget` in Chat (AI as UI Builder):**
   - Instead of replying with plain Markdown text, `genui` streams the interactive [`MascotSlipCard`](lib/catalog.dart) (`MascotSlipWidget`) directly into the chat conversation, pre-filled with the extracted **Shop Name**, **Amount**, and auto-guessed **Category chip**.

3. **Step 3 — Pick Mascot + Snap Selfie + Generate Custom Slip (AI as Artist):**
   - Inside the generated `MascotSlipWidget` card in the chat:
     1. Adjust the guessed category chip if needed.
     2. Pick your favorite mascot (`mascot1.png`–`mascot5.png`).
     3. Tap **Snap Selfie** (or **Gallery**) to capture a selfie.
     4. Tap **GENERATE MASCOT SLIP** to call `gemini-nano-banana-2.1` (`ResponseModalities.image`) via [`GeminiMascotService.generateMascotSlipImage`](lib/services/gemini_service.dart), which blends the mascot + your selfie + a unique scene inferred from the shop/category and renders the generated image right inside the GenUI slip card!
     5. Tap the generated mascot image to zoom in, or tap **SAVE** to save the slip to your phone's gallery.

---

## 🚀 Setup & Running Locally

Firebase credentials (`lib/firebase_options.dart`, `android/app/google-services.json`, `ios/Runner/GoogleService-Info.plist`, and `.env.local.json`) are intentionally excluded from this repository.

### 1. Configure Firebase (for live Gemini AI Logic + Google Search Grounding)

```bash
flutterfire configure
```

*(Or copy [`lib/firebase_options.example.dart`](lib/firebase_options.example.dart) to `lib/firebase_options.dart` if you just want to run the presentation deck in offline demo mode.)*

If your Firebase project enforces App Check during local testing, copy `.env.local.example.json` to `.env.local.json` and paste your registered App Check debug token.

### 2. Run the Interactive 18-Slide macOS Presentation Deck

```bash
# Live Firebase AI Logic + Grounding with Google Search
flutter run -t lib/presentation/main_deck.dart -d macos --release --dart-define-from-file=.env.local.json

# Guaranteed offline stage mode (no Firebase credentials required)
flutter run -t lib/presentation/main_deck.dart -d macos --release --dart-define=DECK_OFFLINE=true
```

### 3. Run the Mobile App (iOS / Android)

```bash
flutter run -t lib/main.dart --dart-define-from-file=.env.local.json
```

# MyWave — Audio Streaming Client

MyWave is a cross-platform Flutter audio streaming client implementing the **Breeze** design system with custom non-Material UI & motion primitives, Signature & Adaptive cover-extracted theming, Telegram authentication (Standalone & Telegram Mini App), hybrid personalized recommendations, six physical & atmospheric player styles over a single shared audio session, and full integration with the **MyWave Go API**.

## Platform Matrix

| Platform | Responsive Shell | Status |
|---|---|---|
| **macOS** | Compact Rail (`700–1159 px`) / Full Sidebar (`>=1160 px`) + 106 px bottom bar | Release bundle verifiable locally (unsigned without Apple signing credentials) |
| **iOS** | Mobile floating dock (`<=699 px`) + compact mini-player + background audio + `PrivacyInfo.xcprivacy` | Unsigned archive verifiable on macOS/Xcode (`--no-codesign`) |
| **Android** | Mobile/tablet adaptive layout + scoped `network_security_config.xml` + media service permissions | Release APK / AAB verifiable locally (unsigned without Play keystore) |
| **Web & Telegram Mini App** | Responsive Desktop & Mobile shell + official `Telegram.WebApp` JS bridge | Production Web release bundle compiled & verified in CI |

## Key Features

- **Telegram Authentication & Account Sync:** Official Telegram Login (OIDC PKCE) on standalone platforms and automatic silent `initData` authentication inside Telegram Mini App. Syncs profile, active sessions, preferences, favorites, followed artists, saved albums, playlists, and listening history across devices.
- **Custom Breeze Design & Motion System:** Eliminates default Material visual styling with custom interactive primitives, critically damped spring physics, and fluid transitions respecting Reduce Motion.
- **Signature & Adaptive Themes:** Two independent persistent toggles — **Dark Mode** and **Match cover colors** — backed by off-UI-thread isolate 64×64 pixel extraction, bounded LRU cache, WCAG AA contrast (`>=4.5:1`), and smooth 820ms ambient crossfades.
- **Six Curated Player Styles + Shared Synced Lyrics Overlay:** `Cinema`, `Vinyl` (calm 15s/rev linear physics), `Tides`, `Cassette`, `Prism`, and `CD Case` share a single playback session and queue. Deprecated styles safely migrate to `Cinema`.
- **Personalized Discovery:** My Wave infinite stream, Daily Wave Mix, Discover Weekly, Release Radar, On Repeat, Recently Played, Artist Radio, and explicit recommendation controls.

## Quickstart (with MyWave Go Backend)

1. Start the Go backend in `../backend`:
   ```bash
   cd ../backend && go run ./cmd/server
   ```
2. Install dependencies and run the Flutter client:
   ```bash
   flutter pub get
   flutter run -d macos --dart-define=API_URL=http://127.0.0.1:8000/api/v1
   ```
3. Run static analysis and tests:
   ```bash
   flutter analyze
   flutter test --coverage
   ```

## Limitations

- Commercial streaming catalogs require an owner-provisioned licensed provider in `mywave-server`; local runs use the deterministic licensed synthetic WAV sample provider.
- Signed App Store / TestFlight / Play Store artifacts require owner signing credentials configured in trusted CI secrets (never stored in Git).

---

## Copyright and License

**Copyright (c) 2026 Devlet Boltaev (devleloper). All rights reserved.**

The source code for **MyWave** (including this repository, currently known as `mywave-client`) is proprietary intellectual property. It is made available on GitHub strictly for viewing, portfolio demonstration, and contributing to this specific repository.

**You are allowed to:**
* **Read and inspect** the source code.
* **Fork** the repository *strictly* for the purpose of submitting Pull Requests back to this original repository.

**You are STRICTLY PROHIBITED from:**
* **Copying, duplicating, or reusing** the code, architecture, or assets (in whole or in part) in your own or third-party projects.
* **Distributing, mirroring, or publishing** the code elsewhere.
* **Using the code** for any commercial, non-commercial, or personal purposes outside of contributing to this original repository.

**Third-Party Packages:** This proprietary license applies to all original MyWave code. Third-party dependencies downloaded from `pub.dev` remain under their respective open-source licenses (e.g., MIT, Apache 2.0).

**Enforcement:** Any unauthorized use, reproduction, or distribution of this code constitutes copyright infringement. Violations will be subject to immediate **DMCA takedown notices** without prior warning and potential legal action.

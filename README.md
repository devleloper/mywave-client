# MyWave — Audio Streaming Client

MyWave is a cross-platform Flutter audio streaming client implementing the **FINAL / Claude** design system with dynamic cover-extracted theming, a unified responsive Mobile & Desktop shell, ten visual player styles over a single shared audio session, and full integration with the **MyWave Go API**.

## Platform Matrix

| Platform | Responsive Shell | Status |
|---|---|---|
| **macOS** | Compact Rail (`700–1159 px`) / Full Sidebar (`>=1160 px`) + 106 px bottom bar | Release bundle verifiable locally (unsigned without Apple signing credentials) |
| **iOS** | Mobile floating dock (`<=699 px`) + compact mini-player + background audio + `PrivacyInfo.xcprivacy` | Unsigned archive verifiable on macOS/Xcode (`--no-codesign`) |
| **Android** | Mobile/tablet adaptive layout + scoped `network_security_config.xml` + media service permissions | Release APK / AAB verifiable locally (unsigned without Play keystore) |
| **Web** | Responsive Desktop & Mobile shell | Supported & built in CI |

## Key Features

- **Unified Mobile & Desktop Interface:** One responsive codebase with two independent persistent toggles — **Dark Mode** and **Match cover colors** — plus WCAG AA contrast protection (`>=4.5:1`).
- **Off-Frame Dynamic Cover Palette:** 64×64 pixel extraction with bounded LRU cache, race-safe track-ID cancellation, pre-warming, and `#293538` fallback for missing/monochrome covers.
- **Ten Visual Styles, One Audio Engine:** `Cinema`, `Vinyl`, `Live lyrics`, `Tides`, `Cassette`, `Halo`, `Studio`, `Prism`, `Echo`, and `CD Case` share a single queue, position, transport, repeat, favorites, volume, and quality session. Switching styles never restarts playback.
- **Honest Audio Quality:** Preferred quality (`Automatic`, `Standard`, `High`, `Lossless`) is stored separately from the actual decoded stream metadata (`Playing now`) reported by the server or local file.
- **Offline Collection & Security:** Local Isar library for downloaded tracks, OS secure storage for Bearer tokens, single-flight token refresh, and private state wipe on Sign Out. See [SECURITY.md](SECURITY.md).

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

# Security Controls — MyWave Flutter Client

Reference baselines audited against:
- **OWASP MASVS v2.1** (`https://mas.owasp.org/MASVS/`)
- **OWASP ASVS v4.0.3** (`https://asvs.owasp.org/`)

## Implemented Client Controls
1. **MASVS-STORAGE-1 (Secure Credential Storage)**: Access & refresh tokens are stored exclusively via `flutter_secure_storage` (iOS/macOS Keychain, Android Keystore). Plaintext `.env` assets are not bundled in release builds.
2. **MASVS-NETWORK-1 (Transport Security)**:
   - iOS `Info.plist`: `NSAllowsArbitraryLoads = false`, cleartext permitted strictly for `NSAllowsLocalNetworking = true` (required for `127.0.0.1` loopback `LocalProxyServer`).
   - Android `network_security_config.xml`: `cleartextTrafficPermitted="false"` globally; loopback `127.0.0.1` / `localhost` / `10.0.2.2` scoped only for local proxy/dev.
   - macOS `Release.entitlements`: App Sandbox enabled with explicit `network.client` and `network.server` (loopback proxy) entitlements only.
3. **MASVS-AUTH-1 (Session Lifecycle & Single-Flight Refresh)**: `AuthInterceptor` sends credentials strictly in HTTP headers (`Authorization: Bearer`), coordinates single-flight refresh rotation, and never leaks secrets into URL query parameters or logs.
4. **MASVS-STORAGE-2 (Session Isolation & Cleanup)**: Sign Out calls `POST /api/v1/auth/logout`, stops audio playback, wipes `LocalProxyServer` credentials, clears secure tokens, and resets private user state (`recentSearches`, `favoriteTrackIds`, `CoverPaletteService` cache).
5. **Apple Privacy Manifest**: `ios/Runner/PrivacyInfo.xcprivacy` declares zero tracking and documents required-reason API categories (`FileTimestamp`, `UserDefaults`).

## Residual Risks & Boundaries
- Native signing certificates/provisioning profiles and Play Store upload keys are intentionally excluded from Git and must be configured in the owner's trusted CI secret store.
- On-device audio downloads store audio files inside the app-private documents directory; device-level full-disk encryption is relied upon for media blobs.

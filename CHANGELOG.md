# Changelog

All notable changes to MyWave are documented in this file.
This project adheres to [Semantic Versioning](https://semver.org/).

## [2.0.0] - 2026-12-24

### Added
- **Telegram Authentication (Standalone & Mini App)**:
  - Official Telegram Mini App `initData` automatic silent sign-in (`POST /api/v1/auth/telegram/webapp`).
  - Standalone Telegram Login / OIDC PKCE (`S256`) flow with cryptographic state & safe deep-link callback (`mywave://auth/callback` & Web `/auth/callback`).
  - Complete removal of ARL input fields, ARL instructions, and raw token entry from user-facing UI.
- **Full MyWave Account & Cross-Device Sync**:
  - Telegram avatar, display name, `@username`, internal MyWave ID, member-since date, active sessions manager (device list + individual revocation), followed artists, saved albums, user playlists, listening history, and permanent account deletion.
- **Atmospheric Welcome & Login Screen**:
  - Deep ocean-blue spatial canvas with slow dynamic lighting, subtle album sleeve depth composition, official-style `Continue with Telegram` CTA, and complete 8-state handling (Initial, Loading, Authenticating, Success, Cancelled, Network Error, Retry, Session Expired).
- **Custom MyWave Design & Motion System**:
  - Centralized `MyWaveMotion` (critically damped springs, fluid easing curves, 80ms–1200ms tiers, Reduce Motion support) and structural tokens (`MyWaveSpacing`, `MyWaveRadius`, `MyWaveBlur`, `MyWaveBreakpoints`, `MyWaveElevation`).
  - Eliminated default Material ripples, ink splashes, highlights, Sliders, ListTiles, FilledButtons, and CircularProgressIndicators across the app with custom `MyWavePressable`, `MyWaveActionButton`, `MyWaveCircleIconButton`, `MyWaveSlider`, `MyWaveLoader`, `MyWaveTile`, `MyWaveSkeleton`, and `MyWaveToast`.
  - Off-UI-thread isolate palette extraction (`CoverPaletteService`) and silky 820ms ambient crossfades between Signature Theme and Adaptive Theme.
- **Artist Screen Redesign**:
  - Full-bleed parallax blurred artist portrait backdrop with seamless dissolve, elevated centered circular portrait, Play / Shuffle / Follow / More controls, collapsing pinned header with smooth title reveal, Latest Release highlight, Popular Tracks, Albums, Singles & EPs, Artist Radio, and dedicated wide Desktop composition.
- **MyWave Hybrid Recommendation Engine**:
  - Personalized Home shelves (`My Wave`, `Recently Played`, `Daily Wave Mix`, `Discover Weekly`, `On Repeat`, `Release Radar`, `Because You Listen To`) omitting empty sections.
  - Real behavioral event telemetry (consent-gated, deduplicated, interruption-safe) and recommendation controls (`More like this`, `Less like this`, `Do not recommend track/artist`, taste reset, optional skippable genre onboarding).
- **Telegram Mini App & Web Production Support**:
  - Conditional native/web DI & storage adapters eliminating Isar/dart:io from Web builds (`flutter build web --release`).
  - Official Telegram WebApp JS bridge (`ready`, `expand`, fullscreen, `BackButton`, `HapticFeedback`, `safeAreaInset`, `start_param` deep links, `activated`/`deactivated` lifecycle).

### Changed
- **Vinyl Player**: Slowed rotation to 15.0 seconds/revolution with linear angular velocity, gentle spin-up/coasting deceleration preserving angle, `ValueNotifier` isolated repaint (zero full-scene rebuilds), and off-screen/Reduce Motion pausing.
- **Player Styles**: Removed `Live lyrics`, `Halo`, `Studio`, and `Echo` styles; retained `Cinema`, `Vinyl`, `Tides`, `Cassette`, `Prism`, and `CD Case` plus the shared temporary synced Lyrics overlay toggle. Legacy saved styles safely migrate to `Cinema`.

### Fixed
- **Player Navigation Bug**: Fixed `Go to Album` / `Go to Artist` from the full-screen player leaving the player overlay stuck above the destination screen. `PlayerNavigationCoordinator` now atomically dismisses all root overlays before pushing destination routes without interrupting active playback or queue state.
- **Lyrics Memory Leak**: Fixed missing `ScrollController.dispose()` in `LyricsViewWidget`.

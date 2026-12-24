import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/platform/telegram_web_app.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/mywave_design_tokens.dart';
import '../../../../core/theme/mywave_motion.dart';
import '../../../../data/datasources/remote/auth_api_client.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_components.dart';

enum WelcomeAuthStatus {
  initial,
  loading,
  authenticating,
  success,
  cancelled,
  networkError,
  sessionExpired,
}

/// Atmospheric Welcome & Telegram Login experience for Standalone apps & Telegram Mini App.
/// Eliminates all ARL / technical token inputs and automatically authenticates inside Telegram Mini App.
class OnboardingScreen extends StatefulWidget {
  final String? callbackCode;
  final String? callbackState;
  final bool sessionExpired;

  const OnboardingScreen({
    super.key,
    this.callbackCode,
    this.callbackState,
    this.sessionExpired = false,
  });

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entryController;
  late final AnimationController _ambientController;

  WelcomeAuthStatus _status = WelcomeAuthStatus.initial;
  String? _statusMessage;
  bool _awaitingExternalReturn = false;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: MyWaveMotion.page,
    )..forward();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 18),
    )..repeat();

    if (widget.sessionExpired) {
      _status = WelcomeAuthStatus.sessionExpired;
      _statusMessage =
          'Your session has expired. Continue with Telegram to pick up where you left off.';
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => _bootstrapAuth());
  }

  @override
  void dispose() {
    _entryController.dispose();
    _ambientController.dispose();
    super.dispose();
  }

  Future<void> _bootstrapAuth() async {
    if (!mounted) return;

    // 1. Complete standalone Telegram OIDC/Login callback if returning with code + state.
    final code = widget.callbackCode?.trim() ?? '';
    final cbState = widget.callbackState?.trim() ?? '';
    if (code.isNotEmpty) {
      await _completeCallbackExchange(code: code, state: cbState);
      return;
    }

    // 2. Inside Telegram Mini App: verify signed initData automatically with zero user friction.
    if (TelegramWebAppBridge.isTelegramMiniApp &&
        TelegramWebAppBridge.initData.isNotEmpty) {
      TelegramWebAppBridge.readyAndExpand();
      await _authenticateTelegramMiniApp();
    }
  }

  Future<void> _authenticateTelegramMiniApp() async {
    if (!getIt.isRegistered<MyWaveSessionClient>()) return;
    setState(() {
      _status = WelcomeAuthStatus.authenticating;
      _statusMessage = 'Signing in with Telegram...';
    });

    try {
      final session = await getIt<MyWaveSessionClient>()
          .signInWithTelegramMiniApp(TelegramWebAppBridge.initData);
      await _finishSignIn(session);
    } on DioException catch (e) {
      if (!mounted) return;
      final code = e.response?.statusCode;
      setState(() {
        _status = code == 401
            ? WelcomeAuthStatus.sessionExpired
            : WelcomeAuthStatus.networkError;
        _statusMessage = code == 401
            ? 'Telegram session expired. Tap Continue with Telegram to refresh.'
            : 'Could not reach MyWave servers. Check your connection and retry.';
      });
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _status = WelcomeAuthStatus.networkError;
        _statusMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = WelcomeAuthStatus.networkError;
        _statusMessage = 'Telegram verification could not complete. Please retry.';
      });
    }
  }

  Future<void> _completeCallbackExchange({
    required String code,
    required String state,
  }) async {
    if (!getIt.isRegistered<MyWaveSessionClient>()) return;
    setState(() {
      _status = WelcomeAuthStatus.authenticating;
      _statusMessage = 'Completing Telegram sign-in...';
    });

    try {
      final session = await getIt<MyWaveSessionClient>()
          .exchangeTelegramCallback(code: code, state: state);
      await _finishSignIn(session);
    } on DioException {
      if (!mounted) return;
      setState(() {
        _status = WelcomeAuthStatus.networkError;
        _statusMessage =
            'Could not verify Telegram authorization. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _status = WelcomeAuthStatus.cancelled;
        _statusMessage = 'Authorization expired or was cancelled. Try again.';
      });
    }
  }

  Future<void> _continueWithTelegram() async {
    if (_status == WelcomeAuthStatus.loading ||
        _status == WelcomeAuthStatus.authenticating) {
      return;
    }

    TelegramWebAppBridge.hapticImpact('light');

    // Inside Telegram Mini App, retry automatic WebApp initData flow directly.
    if (TelegramWebAppBridge.isTelegramMiniApp &&
        TelegramWebAppBridge.initData.isNotEmpty) {
      await _authenticateTelegramMiniApp();
      return;
    }

    if (!getIt.isRegistered<MyWaveSessionClient>()) {
      setState(() {
        _status = WelcomeAuthStatus.networkError;
        _statusMessage = 'Session client is unavailable.';
      });
      return;
    }

    setState(() {
      _status = WelcomeAuthStatus.loading;
      _statusMessage = 'Connecting to Telegram...';
    });

    try {
      final returnUri = kIsWeb && TelegramWebAppBridge.currentWebOrigin.isNotEmpty
          ? '${TelegramWebAppBridge.currentWebOrigin}${AppRoutes.authCallback}'
          : 'mywave://auth/callback';

      final start = await getIt<MyWaveSessionClient>()
          .startTelegramStandaloneLogin(returnUri: returnUri);

      if (!mounted) return;
      setState(() {
        _status = WelcomeAuthStatus.authenticating;
        _awaitingExternalReturn = true;
        _statusMessage = 'Continue in Telegram to confirm your account.';
      });

      final launched = await TelegramWebAppBridge.openExternalUrl(
        start.authorizeUrl,
      );
      if (!launched && mounted) {
        setState(() {
          _awaitingExternalReturn = false;
          _status = WelcomeAuthStatus.cancelled;
          _statusMessage =
              'Could not open Telegram sign-in window. Please try again.';
        });
      }
    } on DioException catch (e) {
      if (!mounted) return;
      final serverMsg = (e.response?.data is Map<String, dynamic>)
          ? ((e.response!.data['error'] as Map<String, dynamic>?)?['message']
                as String?)
          : null;
      setState(() {
        _awaitingExternalReturn = false;
        _status = WelcomeAuthStatus.networkError;
        _statusMessage = serverMsg != null && serverMsg.isNotEmpty
            ? serverMsg
            : 'Unable to reach MyWave servers. Check your connection and try again.';
      });
    } on FormatException catch (e) {
      if (!mounted) return;
      setState(() {
        _awaitingExternalReturn = false;
        _status = WelcomeAuthStatus.networkError;
        _statusMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _awaitingExternalReturn = false;
        _status = WelcomeAuthStatus.networkError;
        _statusMessage = 'Something went wrong starting Telegram sign-in.';
      });
    }
  }

  void _cancelExternalAuth() {
    setState(() {
      _awaitingExternalReturn = false;
      _status = WelcomeAuthStatus.cancelled;
      _statusMessage =
          'Sign-in was cancelled. Tap Continue with Telegram whenever you are ready.';
    });
  }

  Future<void> _finishSignIn(SessionResult session) async {
    if (!mounted) return;
    final cubit = context.read<AppSettingsCubit>();
    await cubit.applySessionProfile(session);
    await cubit.syncFromRemote();
    if (!mounted) return;

    setState(() {
      _status = WelcomeAuthStatus.success;
      _awaitingExternalReturn = false;
      _statusMessage = null;
    });

    final deepRoute = TelegramWebAppBridge.resolveDeepLinkRoute(
      TelegramWebAppBridge.startParam,
    );
    context.go(deepRoute ?? AppRoutes.home);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isWide = size.width >= 860;
    final reduce = MyWaveMotion.isReduced(context);
    final isBusy =
        _status == WelcomeAuthStatus.loading ||
        _status == WelcomeAuthStatus.authenticating;

    final authContent = AnimatedBuilder(
      animation: _entryController,
      builder: (context, child) {
        if (reduce) return child!;
        final anim = CurvedAnimation(
          parent: _entryController,
          curve: MyWaveMotion.easeOutFluid,
        );
        return Opacity(
          opacity: anim.value,
          child: Transform.translate(
            offset: Offset(0, 14 * (1 - anim.value)),
            child: child,
          ),
        );
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: isWide
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            const MyWaveBrandIcon(
              size: 60,
              borderRadius: 16,
              forceSignatureTheme: true,
            ),
            const SizedBox(height: 26),
            Text(
              'MyWave',
              textAlign: isWide ? TextAlign.left : TextAlign.center,
              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                color: Colors.white,
                fontSize: isWide ? 54 : 44,
                fontWeight: FontWeight.w800,
                letterSpacing: -1.8,
                height: 1.02,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Sound, shaped around you.',
              textAlign: isWide ? TextAlign.left : TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: const Color(0xFFB7CBD8),
                fontSize: 17,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 36),
            SizedBox(
              width: double.infinity,
              child: MyWaveActionButton(
                key: const Key('welcome_telegram_button'),
                label: isBusy
                    ? (_status == WelcomeAuthStatus.authenticating
                          ? 'Authenticating...'
                          : 'Connecting...')
                    : (_status == WelcomeAuthStatus.networkError
                          ? 'Retry with Telegram'
                          : 'Continue with Telegram'),
                variant: MyWaveButtonVariant.telegram,
                height: 54,
                borderRadius: MyWaveRadius.allLg,
                loading: isBusy,
                leading: const TelegramLogoIcon(size: 20),
                onPressed: isBusy ? null : _continueWithTelegram,
              ),
            ),
            if (_awaitingExternalReturn) ...[
              const SizedBox(height: 12),
              MyWaveActionButton(
                key: const Key('welcome_cancel_auth_button'),
                label: 'Cancel',
                variant: MyWaveButtonVariant.ghost,
                height: 44,
                onPressed: _cancelExternalAuth,
              ),
            ],
            AnimatedSize(
              duration: MyWaveMotion.resolve(context, MyWaveMotion.micro),
              curve: MyWaveMotion.easeOutFluid,
              child: _statusMessage == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: _AuthStatusBanner(
                        status: _status,
                        message: _statusMessage!,
                      ),
                    ),
            ),
            const SizedBox(height: 22),
            Text(
              'Instant sync across iOS, Android, macOS, Web & Telegram.',
              textAlign: isWide ? TextAlign.left : TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.48),
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      backgroundColor: const Color(0xFF04101D),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Deep atmospheric ocean-blue spatial background with soft moving light
          RepaintBoundary(
            child: AnimatedBuilder(
              animation: _ambientController,
              builder: (_, _) {
                final phase = reduce
                    ? 0.0
                    : _ambientController.value * 2 * math.pi;
                return CustomPaint(
                  painter: _AtmosphericOceanPainter(phase: phase),
                );
              },
            ),
          ),

          // Subtle ambient artwork depth field (presences music without clutter)
          IgnorePointer(
            child: _AmbientAlbumPresenceLayer(
              controller: _ambientController,
              reduceMotion: reduce,
              isWide: isWide,
            ),
          ),

          // Main responsive composition
          SafeArea(
            child: isWide
                ? Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 72,
                      vertical: 40,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 6,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: authContent,
                          ),
                        ),
                        const SizedBox(width: 48),
                        Expanded(
                          flex: 5,
                          child: Center(
                            child: _WelcomeStageArtwork(
                              controller: _ambientController,
                              reduceMotion: reduce,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(28, 32, 28, 36),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight - 68,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const SizedBox(height: 12),
                            _WelcomeStageArtwork(
                              controller: _ambientController,
                              reduceMotion: reduce,
                              compact: true,
                            ),
                            const SizedBox(height: 28),
                            authContent,
                          ],
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _AuthStatusBanner extends StatelessWidget {
  final WelcomeAuthStatus status;
  final String message;

  const _AuthStatusBanner({required this.status, required this.message});

  @override
  Widget build(BuildContext context) {
    final isError =
        status == WelcomeAuthStatus.networkError ||
        status == WelcomeAuthStatus.sessionExpired;
    final accent = isError
        ? const Color(0xFFFF888C)
        : (status == WelcomeAuthStatus.cancelled
              ? const Color(0xFFB7CBD8)
              : const Color(0xFF36E0CE));

    return Container(
      key: const Key('welcome_status_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.12),
        borderRadius: MyWaveRadius.allMd,
        border: Border.all(color: accent.withValues(alpha: 0.34)),
      ),
      child: Row(
        children: [
          Icon(
            isError
                ? Icons.error_outline_rounded
                : (status == WelcomeAuthStatus.cancelled
                      ? Icons.info_outline_rounded
                      : Icons.waves_rounded),
            color: accent,
            size: 18,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.90),
                fontSize: 13,
                fontWeight: FontWeight.w500,
                height: 1.38,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeStageArtwork extends StatelessWidget {
  final AnimationController controller;
  final bool reduceMotion;
  final bool compact;

  const _WelcomeStageArtwork({
    required this.controller,
    required this.reduceMotion,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final frameSize = compact ? 196.0 : 320.0;
    return AnimatedBuilder(
      animation: controller,
      builder: (_, child) {
        final dy = reduceMotion
            ? 0.0
            : math.sin(controller.value * 2 * math.pi) * 6.0;
        return Transform.translate(offset: Offset(0, dy), child: child);
      },
      child: SizedBox(
        width: frameSize,
        height: frameSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Soft deep ocean halo behind central vinyl/wave centerpiece
            Container(
              width: frameSize * 0.92,
              height: frameSize * 0.92,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF36E0CE).withValues(alpha: 0.24),
                    const Color(0xFF1A6FA8).withValues(alpha: 0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
            // Architectural layered music cards hinting at album sleeves in space
            Transform.translate(
              offset: Offset(-frameSize * 0.16, frameSize * 0.06),
              child: Transform.rotate(
                angle: -0.10,
                child: _SleeveTile(
                  size: frameSize * 0.56,
                  colors: const [Color(0xFF103754), Color(0xFF061626)],
                  accent: const Color(0xFF56B7FF),
                ),
              ),
            ),
            Transform.translate(
              offset: Offset(frameSize * 0.16, -frameSize * 0.05),
              child: Transform.rotate(
                angle: 0.09,
                child: _SleeveTile(
                  size: frameSize * 0.56,
                  colors: const [Color(0xFF134857), Color(0xFF071B26)],
                  accent: const Color(0xFF36E0CE),
                ),
              ),
            ),
            // Centerpiece Breeze glass sleeve with signature MyWave mark
            Container(
              width: frameSize * 0.64,
              height: frameSize * 0.64,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(compact ? 22 : 28),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF13476B), Color(0xFF082036), Color(0xFF051321)],
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.16),
                  width: 1.1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.52),
                    blurRadius: 42,
                    offset: const Offset(0, 20),
                  ),
                ],
              ),
              child: Center(
                child: Image.asset(
                  'assets/brand/mascot_original.png',
                  width: frameSize * 0.40,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => MyWaveBrandIcon(
                    size: frameSize * 0.34,
                    borderRadius: 18,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SleeveTile extends StatelessWidget {
  final double size;
  final List<Color> colors;
  final Color accent;

  const _SleeveTile({
    required this.size,
    required this.colors,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.42),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Container(
            width: size * 0.34,
            height: 4,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.45),
              borderRadius: MyWaveRadius.allPill,
            ),
          ),
        ),
      ),
    );
  }
}

class _AmbientAlbumPresenceLayer extends StatelessWidget {
  final AnimationController controller;
  final bool reduceMotion;
  final bool isWide;

  const _AmbientAlbumPresenceLayer({
    required this.controller,
    required this.reduceMotion,
    required this.isWide,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (_, _) {
        final t = reduceMotion ? 0.0 : controller.value * 2 * math.pi;
        return Stack(
          children: [
            Positioned(
              top: -80 + math.sin(t) * 14,
              right: isWide ? 140 : -60,
              child: Container(
                width: 280,
                height: 280,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF1F87C4).withValues(alpha: 0.16),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              bottom: -100 + math.cos(t) * 12,
              left: isWide ? 60 : -80,
              child: Container(
                width: 320,
                height: 320,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFF36E0CE).withValues(alpha: 0.12),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _AtmosphericOceanPainter extends CustomPainter {
  final double phase;
  const _AtmosphericOceanPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;

    // Deep midnight ocean base
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          stops: [0.0, 0.48, 1.0],
          colors: [Color(0xFF040F1C), Color(0xFF071E34), Color(0xFF04101D)],
        ).createShader(rect),
    );

    // Subtle drifting horizon light
    final glowCenter = Offset(
      size.width * (0.62 + 0.06 * math.cos(phase)),
      size.height * (0.28 + 0.04 * math.sin(phase)),
    );
    canvas.drawCircle(
      glowCenter,
      size.longestSide * 0.55,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF0E4B73).withValues(alpha: 0.42),
            const Color(0xFF0B3252).withValues(alpha: 0.16),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(
          Rect.fromCircle(center: glowCenter, radius: size.longestSide * 0.55),
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _AtmosphericOceanPainter old) =>
      old.phase != phase;
}

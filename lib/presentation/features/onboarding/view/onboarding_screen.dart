import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../data/datasources/local/auth_storage.dart';
import '../../../../data/datasources/remote/auth_api_client.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _tokenController = TextEditingController();
  final FocusNode _tokenFocus = FocusNode();
  bool _isLoading = false;
  bool _obscureToken = true;
  String? _errorMessage;
  late final AnimationController _entryController;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    )..forward();
    _tokenController.addListener(() {
      if (_errorMessage != null) {
        setState(() => _errorMessage = null);
      } else {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _entryController.dispose();
    _tokenController.dispose();
    _tokenFocus.dispose();
    super.dispose();
  }

  bool get _canSubmit => !_isLoading && _tokenController.text.trim().isNotEmpty;

  Future<void> _submit() async {
    if (!_canSubmit) return;
    final token = _tokenController.text.trim();
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      if (getIt.isRegistered<MyWaveSessionClient>()) {
        final session = await getIt<MyWaveSessionClient>().signInWithToken(token);
        if (mounted) {
          final cubit = context.read<AppSettingsCubit>();
          await cubit.setUserIdentity(
            displayName: session.displayName,
            tier: session.tier,
          );
          await cubit.syncFromRemote();
        }
      } else if (getIt.isRegistered<AuthStorage>()) {
        await getIt<AuthStorage>().saveToken(token);
      }

      if (mounted) {
        context.go(AppRoutes.home);
      }
    } on FormatException catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e.message;
        });
      }
    } on DioException {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Could not reach MyWave API. Check server URL and try again.';
        });
      }
    } on PlatformException {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage =
              'Could not save session in system keychain. Please try again.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Sign-in failed unexpectedly. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    final heroPanel = _MoonlitSurfHero(isWide: isWide);

    final formPanel = AnimatedBuilder(
      animation: _entryController,
      builder: (context, child) {
        if (reduceMotion) return child!;
        final formAnim = CurvedAnimation(
          parent: _entryController,
          curve: const Interval(0.18, 0.94, curve: Cubic(0.2, 0, 0, 1)),
        );
        return Opacity(
          opacity: formAnim.value,
          child: Transform.translate(
            offset: Offset(0, 12 * (1 - formAnim.value)),
            child: child,
          ),
        );
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Welcome to MyWave',
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -1.0,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Enter your streaming access token to sign in.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: mw.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 30),
            Text(
              'Access token',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            Focus(
              child: Builder(
                builder: (ctx) {
                  final focused = _tokenFocus.hasFocus;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 120),
                    height: 58,
                    decoration: BoxDecoration(
                      color: mw.isDark
                          ? Colors.white.withValues(alpha: 0.07)
                          : mw.surface,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(
                        color: _errorMessage != null
                            ? mw.danger
                            : (focused ? mw.action : mw.glassBorder),
                        width: focused ? 2 : 1,
                      ),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      children: [
                        Icon(
                          Icons.vpn_key_outlined,
                          color: mw.textSecondary,
                          size: 20,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            key: const Key('welcome_token_field'),
                            controller: _tokenController,
                            focusNode: _tokenFocus,
                            obscureText: _obscureToken,
                            enableSuggestions: false,
                            autocorrect: false,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) => _submit(),
                            style: TextStyle(
                              color: mw.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              hintText: '••••  ••••  ••••  ••••',
                              hintStyle: TextStyle(
                                color: mw.textSecondary.withValues(alpha: 0.55),
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: _obscureToken ? 'Show token' : 'Hide token',
                          onPressed: () =>
                              setState(() => _obscureToken = !_obscureToken),
                          icon: Icon(
                            _obscureToken
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            color: mw.textSecondary,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: const Cubic(0.2, 0, 0, 1),
              child: _errorMessage == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        _errorMessage!,
                        key: const Key('welcome_error_text'),
                        style: TextStyle(
                          color: mw.danger,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 48,
              child: FilledButton(
                key: const Key('welcome_continue_button'),
                onPressed: _canSubmit ? _submit : null,
                style: FilledButton.styleFrom(
                  backgroundColor: mw.action,
                  foregroundColor: mw.onAction,
                  disabledBackgroundColor: mw.action.withValues(alpha: 0.35),
                  disabledForegroundColor: mw.onAction.withValues(alpha: 0.65),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: _isLoading
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: mw.onAction,
                        ),
                      )
                    : const Text(
                        'Continue',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );

    return Scaffold(
      backgroundColor: mw.background,
      body: MyWaveAmbientBackground(
        child: isWide
            ? Row(
                children: [
                  Expanded(flex: 5, child: heroPanel),
                  Expanded(
                    flex: 5,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(40),
                        child: formPanel,
                      ),
                    ),
                  ),
                ],
              )
            : SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(height: 320, child: heroPanel),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 16, 24, 36),
                      child: formPanel,
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _MoonlitSurfHero extends StatelessWidget {
  final bool isWide;

  const _MoonlitSurfHero({required this.isWide});

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    return ClipRRect(
      borderRadius: isWide
          ? const BorderRadius.horizontal(right: Radius.circular(28))
          : BorderRadius.zero,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  const Color(0xFF03152E),
                  mw.matchCoverColors && !mw.coverPalette.isFallback
                      ? mw.playerLight
                      : const Color(0xFF006677),
                  mw.matchCoverColors && !mw.coverPalette.isFallback
                      ? mw.playerAccent.withValues(alpha: 0.7)
                      : const Color(0xFF4DDAC0),
                ],
              ),
            ),
          ),
          // Moon halo behind mascot
          Center(
            child: Container(
              width: isWide ? 240 : 180,
              height: isWide ? 240 : 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.24),
              ),
            ),
          ),
          // Surfer Bear Mascot from Figma FINAL / Claude
          Center(
            child: Image.asset(
              'assets/brand/mascot_original.png',
              width: isWide ? 200 : 154,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => Icon(
                Icons.waves_rounded,
                size: 88,
                color: mw.action,
              ),
            ),
          ),
          // Contrast gradient fading cleanly into screen background
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.55, 1.0],
                colors: [
                  Colors.black.withValues(alpha: 0.2),
                  Colors.transparent,
                  mw.background,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

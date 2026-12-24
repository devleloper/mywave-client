import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:screen_corner_radius/screen_corner_radius.dart';

import 'core/di/injection.dart';
import 'core/platform/telegram_web_app.dart';
import 'core/router/app_router.dart';
import 'core/services/player_transition_service.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/mywave_motion.dart';
import 'presentation/core/bloc/app_settings_cubit.dart';
import 'presentation/core/bloc/theme_cubit.dart';
import 'presentation/features/player/bloc/audio_player_bloc.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (TelegramWebAppBridge.isTelegramMiniApp) {
    TelegramWebAppBridge.readyAndExpand();
  }
  try {
    await dotenv.load(fileName: '.env');
  } catch (_) {
    // Optional local .env file; compile-time --dart-define values still apply.
  }
  await configureDependencies();

  try {
    final ScreenRadius? radius = await ScreenCornerRadius.get();
    if (radius != null) {
      getIt<PlayerTransitionService>().setCornerRadius(radius.topLeft);
    } else {
      getIt<PlayerTransitionService>().setCornerRadius(38.0);
    }
  } catch (e) {
    getIt<PlayerTransitionService>().setCornerRadius(38.0);
    debugPrint('ScreenCornerRadius plugin not available: $e');
  }

  runApp(const MyWaveApp());
}

class MyWaveApp extends StatelessWidget {
  const MyWaveApp({super.key});

  @override
  Widget build(BuildContext context) {
    final appRouter = getIt<AppRouter>().router;

    return MultiBlocProvider(
      providers: [
        BlocProvider<AudioPlayerBloc>.value(value: getIt<AudioPlayerBloc>()),
        BlocProvider<AppSettingsCubit>.value(value: getIt<AppSettingsCubit>()),
        BlocProvider<ThemeCubit>.value(value: getIt<ThemeCubit>()),
      ],
      child: BlocBuilder<AppSettingsCubit, AppSettingsState>(
        builder: (context, settingsState) {
          final isDark = settingsState.settings.isDarkMode;
          final matchCover = settingsState.settings.matchCoverColors;
          final palette = settingsState.activePalette;
          final hasActive = settingsState.hasActiveTrack;

          return MaterialApp.router(
            title: 'MyWave',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.buildTheme(
              isDark: false,
              matchCoverColors: matchCover,
              coverPalette: palette,
              hasActiveTrack: hasActive,
            ),
            darkTheme: AppTheme.buildTheme(
              isDark: true,
              matchCoverColors: matchCover,
              coverPalette: palette,
              hasActiveTrack: hasActive,
            ),
            themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
            themeAnimationDuration: MyWaveMotion.ambient,
            themeAnimationCurve: MyWaveMotion.easeInOutFluid,
            routerConfig: appRouter,
          );
        },
      ),
    );
  }
}

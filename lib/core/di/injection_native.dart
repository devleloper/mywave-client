import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:injectable/injectable.dart';

import '../../data/datasources/local/auth_storage.dart';
import '../../data/datasources/local/settings_storage.dart';
import '../../data/datasources/remote/auth_api_client.dart';
import '../../presentation/core/bloc/app_settings_cubit.dart';
import '../../presentation/core/bloc/theme_cubit.dart';
import '../services/local_proxy_server.dart';
import '../services/player_transition_service.dart';
import '../theme/cover_palette_service.dart';
import 'injection.config.dart';

final GetIt getIt = GetIt.instance;

@InjectableInit(
  initializerName: 'init',
  preferRelativeImports: true,
  asExtension: true,
)
Future<void> configureDependencies() async {
  if (!getIt.isRegistered<LocalProxyServer>()) {
    getIt.registerSingleton<LocalProxyServer>(LocalProxyServer());
  }

  await getIt.init();
  await getIt<LocalProxyServer>().start();

  if (!getIt.isRegistered<SettingsStorage>()) {
    getIt.registerLazySingleton<SettingsStorage>(() => LocalSettingsStorage());
  }

  if (!getIt.isRegistered<CoverPaletteService>()) {
    getIt.registerLazySingleton<CoverPaletteService>(
      () => CoverPaletteService(),
    );
  }

  if (!getIt.isRegistered<MyWaveSessionClient>()) {
    getIt.registerLazySingleton<MyWaveSessionClient>(
      () => MyWaveSessionClient(getIt<Dio>(), getIt<AuthStorage>()),
    );
  }

  if (!getIt.isRegistered<AppSettingsCubit>()) {
    final cubit = AppSettingsCubit(
      storage: getIt<SettingsStorage>(),
      paletteService: getIt<CoverPaletteService>(),
      sessionClient: getIt<MyWaveSessionClient>(),
    );
    await cubit.initialize();
    getIt.registerSingleton<AppSettingsCubit>(cubit);
  }

  if (!getIt.isRegistered<ThemeCubit>()) {
    getIt.registerLazySingleton<ThemeCubit>(() => ThemeCubit());
  }

  if (!getIt.isRegistered<PlayerTransitionService>()) {
    getIt.registerLazySingleton<PlayerTransitionService>(
      () => PlayerTransitionService(),
    );
  }
}

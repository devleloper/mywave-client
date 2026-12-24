import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';

import '../../data/datasources/local/audio_player_service.dart';
import '../../data/datasources/local/auth_storage.dart';
import '../../data/datasources/local/settings_storage.dart';
import '../../data/datasources/local/track_storage.dart';
import '../../data/datasources/remote/auth_api_client.dart';
import '../../data/datasources/remote/catalog_repository_impl.dart';
import '../../domain/repositories/audio_player_repository.dart';
import '../../domain/repositories/catalog_repository.dart';
import '../../presentation/core/bloc/app_settings_cubit.dart';
import '../../presentation/core/bloc/theme_cubit.dart';
import '../../presentation/features/album/bloc/album_bloc.dart';
import '../../presentation/features/artist/bloc/artist_bloc.dart';
import '../../presentation/features/collection/bloc/collection_bloc.dart';
import '../../presentation/features/home/bloc/home_bloc.dart';
import '../../presentation/features/player/bloc/audio_player_bloc.dart';
import '../../presentation/features/search/bloc/search_bloc.dart';
import '../network/network_module.dart';
import '../router/app_router.dart';
import '../services/local_proxy_server.dart';
import '../services/player_transition_service.dart';
import '../theme/cover_palette_service.dart';

final GetIt getIt = GetIt.instance;

class _WebNetworkModule extends NetworkModule {}

Future<void> configureDependencies() async {
  if (!getIt.isRegistered<LocalProxyServer>()) {
    getIt.registerSingleton<LocalProxyServer>(LocalProxyServer());
  }
  if (!getIt.isRegistered<AppRouter>()) {
    getIt.registerSingleton<AppRouter>(AppRouter());
  }
  if (!getIt.isRegistered<AuthStorage>()) {
    getIt.registerLazySingleton<AuthStorage>(() => AuthStorageImpl());
  }
  if (!getIt.isRegistered<Dio>()) {
    getIt.registerLazySingleton<Dio>(
      () => _WebNetworkModule().dio(getIt<AuthStorage>()),
    );
  }
  if (!getIt.isRegistered<TrackStorage>()) {
    getIt.registerLazySingleton<TrackStorage>(() => InMemoryTrackStorage());
  }
  if (!getIt.isRegistered<CatalogRepository>()) {
    getIt.registerLazySingleton<CatalogRepository>(
      () => CatalogRepositoryImpl(getIt<Dio>()),
    );
  }
  if (!getIt.isRegistered<AudioPlayerRepository>()) {
    getIt.registerLazySingleton<AudioPlayerRepository>(
      () => AudioPlayerServiceImpl(
        getIt<AuthStorage>(),
        getIt<LocalProxyServer>(),
      ),
    );
  }
  if (!getIt.isRegistered<AudioPlayerBloc>()) {
    getIt.registerLazySingleton<AudioPlayerBloc>(
      () => AudioPlayerBloc(
        getIt<AudioPlayerRepository>(),
        getIt<CatalogRepository>(),
      ),
    );
  }
  if (!getIt.isRegistered<CollectionBloc>()) {
    getIt.registerFactory<CollectionBloc>(
      () => CollectionBloc(getIt<TrackStorage>()),
    );
  }
  if (!getIt.isRegistered<HomeBloc>()) {
    getIt.registerFactory<HomeBloc>(() => HomeBloc(getIt<CatalogRepository>()));
  }
  if (!getIt.isRegistered<SearchBloc>()) {
    getIt.registerFactory<SearchBloc>(
      () => SearchBloc(getIt<CatalogRepository>()),
    );
  }
  if (!getIt.isRegistered<AlbumBloc>()) {
    getIt.registerFactory<AlbumBloc>(
      () => AlbumBloc(getIt<CatalogRepository>()),
    );
  }
  if (!getIt.isRegistered<ArtistBloc>()) {
    getIt.registerFactory<ArtistBloc>(
      () => ArtistBloc(getIt<CatalogRepository>()),
    );
  }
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

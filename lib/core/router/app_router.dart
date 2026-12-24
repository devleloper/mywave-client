import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:injectable/injectable.dart';

import '../../data/datasources/local/auth_storage.dart';
import '../../presentation/features/album/view/album_screen.dart';
import '../../presentation/features/artist/view/artist_screen.dart';
import '../../presentation/features/collection/view/collection_screen.dart';
import '../../presentation/features/home/view/home_screen.dart';
import '../../presentation/features/main/view/main_layout.dart';
import '../../presentation/features/onboarding/view/onboarding_screen.dart';
import '../../presentation/features/profile/view/profile_screen.dart';
import '../../presentation/features/search/view/search_screen.dart';
import '../di/injection.dart';
import '../theme/mywave_motion.dart';
import 'routes.dart';

CustomTransitionPage<void> _buildFluidPage(
  GoRouterState state,
  Widget child, {
  Offset beginOffset = const Offset(0.035, 0),
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: MyWaveMotion.page,
    reverseTransitionDuration: MyWaveMotion.component,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (MyWaveMotion.isReduced(context)) {
        return FadeTransition(opacity: animation, child: child);
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: MyWaveMotion.easeOutFluid,
        reverseCurve: MyWaveMotion.easeInExit,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: beginOffset,
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}

@singleton
class AppRouter {
  late final GoRouter router = GoRouter(
    initialLocation: AppRoutes.home,
    redirect: (context, state) async {
      final authStorage = getIt<AuthStorage>();
      final token = await authStorage.getToken();
      final loc = state.matchedLocation;
      final isOnboarding = loc == AppRoutes.onboarding;
      final isAuthCallback = loc == AppRoutes.authCallback;

      // Allow OAuth/Telegram deep-link callback to pass through to OnboardingScreen with code/state.
      if (isAuthCallback) {
        final code = state.uri.queryParameters['code'] ?? '';
        final cbState = state.uri.queryParameters['state'] ?? '';
        return '${AppRoutes.onboarding}?code=${Uri.encodeComponent(code)}&state=${Uri.encodeComponent(cbState)}';
      }

      if (token == null || token.isEmpty) {
        if (isOnboarding) return null;
        return AppRoutes.onboarding;
      }

      if (isOnboarding) {
        return AppRoutes.home;
      }

      return null;
    },
    routes: [
      GoRoute(
        path: AppRoutes.onboarding,
        pageBuilder: (context, state) => _buildFluidPage(
          state,
          OnboardingScreen(
            callbackCode: state.uri.queryParameters['code'],
            callbackState: state.uri.queryParameters['state'],
            sessionExpired: state.uri.queryParameters['reason'] == 'expired',
          ),
          beginOffset: Offset.zero,
        ),
      ),
      GoRoute(
        path: AppRoutes.authCallback,
        builder: (context, state) => OnboardingScreen(
          callbackCode: state.uri.queryParameters['code'],
          callbackState: state.uri.queryParameters['state'],
        ),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainLayout(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.home,
                builder: (context, state) => const HomeScreen(),
                routes: _metadataRoutes,
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.search,
                builder: (context, state) => const SearchScreen(),
                routes: _metadataRoutes,
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.collection,
                builder: (context, state) => const CollectionScreen(),
                routes: _metadataRoutes,
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.profile,
                builder: (context, state) => const ProfileScreen(),
                routes: _metadataRoutes,
              ),
            ],
          ),
        ],
      ),
    ],
  );

  static final List<RouteBase> _metadataRoutes = [
    GoRoute(
      path: '${AppRoutes.album}/:id',
      pageBuilder: (context, state) =>
          _buildFluidPage(state, AlbumScreen(albumId: state.pathParameters['id']!)),
      routes: _nestedMetadataRoutes,
    ),
    GoRoute(
      path: '${AppRoutes.artist}/:id',
      pageBuilder: (context, state) => _buildFluidPage(
        state,
        ArtistScreen(artistId: state.pathParameters['id']!),
      ),
      routes: _nestedMetadataRoutes,
    ),
  ];

  static final List<RouteBase> _nestedMetadataRoutes = [
    GoRoute(
      path: 'album/:id',
      pageBuilder: (context, state) =>
          _buildFluidPage(state, AlbumScreen(albumId: state.pathParameters['id']!)),
    ),
    GoRoute(
      path: 'artist/:id',
      pageBuilder: (context, state) => _buildFluidPage(
        state,
        ArtistScreen(artistId: state.pathParameters['id']!),
      ),
    ),
  ];
}

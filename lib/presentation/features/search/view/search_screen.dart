import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/routes.dart';
import '../../../../core/theme/mywave_design_tokens.dart';
import '../../../../core/theme/mywave_tokens.dart';
import '../../../../domain/entities/playback_context.dart';
import '../../../core/bloc/app_settings_cubit.dart';
import '../../../widgets/ambient_scaffold.dart';
import '../../../widgets/mywave_components.dart';
import '../../../widgets/mywave_modals.dart';
import '../../player/bloc/audio_player_bloc.dart';
import '../../player/bloc/audio_player_event.dart';
import '../bloc/search_bloc.dart';
import '../bloc/search_event.dart';
import '../bloc/search_state.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  late final SearchBloc _searchBloc;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchBloc = getIt<SearchBloc>();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    _searchBloc.close();
    super.dispose();
  }

  void _onChanged(String raw) {
    setState(() {});
    _debounce?.cancel();
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      _searchBloc.add(ClearSearchEvent());
      return;
    }
    // 250ms debounce per motion spec; cancels previous pending timer.
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (!mounted || _controller.text.trim() != trimmed) return;
      _searchBloc.add(PerformSearchEvent(trimmed));
      context.read<AppSettingsCubit>().addRecentSearch(trimmed);
    });
  }

  void _runImmediate(String query) {
    _debounce?.cancel();
    _controller.text = query;
    _controller.selection = TextSelection.collapsed(offset: query.length);
    setState(() {});
    _searchBloc.add(PerformSearchEvent(query));
    context.read<AppSettingsCubit>().addRecentSearch(query);
  }

  void _clear() {
    _debounce?.cancel();
    _controller.clear();
    setState(() {});
    _searchBloc.add(ClearSearchEvent());
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 700;
    final hPad = width >= 1160 ? 44.0 : (width <= 370 ? 16.0 : 20.0);

    return BlocProvider.value(
      value: _searchBloc,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  hPad,
                  isDesktop ? 28 : 14,
                  hPad,
                  14,
                ),
                child: Text(
                  'Search',
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontSize: isDesktop ? 40 : 32,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: hPad),
                child: Container(
                  height: 52,
                  decoration: BoxDecoration(
                    color: mw.glassSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _focusNode.hasFocus ? mw.action : mw.glassBorder,
                      width: _focusNode.hasFocus ? 1.8 : 1,
                    ),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      Icon(Icons.search_rounded, color: mw.textSecondary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          key: const Key('search_input_field'),
                          controller: _controller,
                          focusNode: _focusNode,
                          onChanged: _onChanged,
                          onSubmitted: (v) {
                            if (v.trim().isNotEmpty) _runImmediate(v.trim());
                          },
                          style: TextStyle(color: mw.textPrimary, fontSize: 15),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: 'Tracks, albums, artists',
                            hintStyle: TextStyle(color: mw.textSecondary),
                          ),
                        ),
                      ),
                      if (_controller.text.isNotEmpty)
                        MyWaveCircleIconButton(
                          icon: Icons.close_rounded,
                          iconColor: mw.textSecondary,
                          iconSize: 20,
                          size: 38,
                          semanticLabel: 'Clear search',
                          onTap: _clear,
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: BlocBuilder<SearchBloc, SearchState>(
                  builder: (context, state) {
                    return AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      child: switch (state) {
                        SearchLoading() => const Center(
                          key: ValueKey('search_loading'),
                          child: MyWaveLoader(),
                        ),
                        SearchError(:final message) => Center(
                          key: const ValueKey('search_error'),
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  message,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: mw.danger),
                                ),
                                const SizedBox(height: 12),
                                MyWaveActionButton(
                                  label: 'Retry',
                                  variant: MyWaveButtonVariant.secondary,
                                  onPressed: () {
                                    if (_controller.text.trim().isNotEmpty) {
                                      _runImmediate(_controller.text.trim());
                                    }
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                        SearchLoaded() => _SearchLoadedBody(
                            key: ValueKey('search_loaded_${_controller.text}'),
                            state: state,
                            query: _controller.text.trim(),
                            hPad: hPad,
                            isDesktop: isDesktop,
                          ),
                        _ => _RecentSearchesBody(
                            key: const ValueKey('search_recent'),
                            hPad: hPad,
                            onSelectQuery: _runImmediate,
                          ),
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecentSearchesBody extends StatelessWidget {
  final double hPad;
  final ValueChanged<String> onSelectQuery;

  const _RecentSearchesBody({
    super.key,
    required this.hPad,
    required this.onSelectQuery,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final recents = context.watch<AppSettingsCubit>().state.settings.recentSearches;

    if (recents.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_rounded,
                size: 44,
                color: mw.textSecondary.withValues(alpha: 0.45),
              ),
              const SizedBox(height: 12),
              Text(
                'Search tracks, albums, and artists',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: mw.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 160),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent searches',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            MyWaveActionButton(
              label: 'Clear all',
              variant: MyWaveButtonVariant.ghost,
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              onPressed: () =>
                  context.read<AppSettingsCubit>().clearRecentSearches(),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (final q in recents)
          MyWaveTile(
            leading: Icon(Icons.history_rounded, color: mw.textSecondary),
            title: Text(q, style: Theme.of(context).textTheme.titleSmall),
            trailing: MyWaveCircleIconButton(
              icon: Icons.close_rounded,
              iconColor: mw.textSecondary,
              iconSize: 18,
              size: 38,
              semanticLabel: 'Remove search',
              onTap: () =>
                  context.read<AppSettingsCubit>().removeRecentSearch(q),
            ),
            onTap: () => onSelectQuery(q),
          ),
      ],
    );
  }
}

class _SearchLoadedBody extends StatelessWidget {
  final SearchLoaded state;
  final String query;
  final double hPad;
  final bool isDesktop;

  const _SearchLoadedBody({
    super.key,
    required this.state,
    required this.query,
    required this.hPad,
    required this.isDesktop,
  });

  @override
  Widget build(BuildContext context) {
    final mw = context.mw;
    final hasAny = state.tracks.isNotEmpty ||
        state.albums.isNotEmpty ||
        state.artists.isNotEmpty;

    if (!hasAny) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No results for "$query"',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: mw.textSecondary,
            ),
          ),
        ),
      );
    }

    final activeTrackId =
        context.watch<AudioPlayerBloc>().state.currentTrack?.id;

    return ListView(
      padding: EdgeInsets.fromLTRB(hPad, 0, hPad, isDesktop ? 40 : 176),
      children: [
        if (state.artists.isNotEmpty) ...[
          Text('Artists', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          SizedBox(
            height: 118,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: state.artists.length,
              separatorBuilder: (_, _) => const SizedBox(width: 16),
              itemBuilder: (_, idx) {
                final art = state.artists[idx];
                return MyWavePressable(
                  onTap: () => context.push('/${AppRoutes.artist}/${art.id}'),
                  borderRadius: MyWaveRadius.allMd,
                  child: SizedBox(
                    width: 86,
                    child: Column(
                      children: [
                        MyWaveCoverArtwork(
                          url: art.pictureUrl,
                          width: 74,
                          height: 74,
                          circular: true,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          art.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: mw.textPrimary),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
        ],
        if (state.albums.isNotEmpty) ...[
          Text('Albums', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 12),
          SizedBox(
            height: 166,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: state.albums.length,
              separatorBuilder: (_, _) => const SizedBox(width: 14),
              itemBuilder: (_, idx) {
                final alb = state.albums[idx];
                return MyWavePressable(
                  onTap: () => context.push('/${AppRoutes.album}/${alb.id}'),
                  borderRadius: MyWaveRadius.allMd,
                  child: SizedBox(
                    width: 120,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        MyWaveCoverArtwork(
                          url: alb.coverUrl,
                          width: 120,
                          height: 120,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          alb.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(fontSize: 13),
                        ),
                        Text(
                          alb.artist?.name ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: mw.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 20),
        ],
        if (state.tracks.isNotEmpty) ...[
          Text('Tracks', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          for (final tr in state.tracks)
            MyWaveTile(
              highlighted: tr.id == activeTrackId,
              leading: MyWavePressable(
                onTap: () {
                  if (tr.album != null) {
                    context.push('/${AppRoutes.album}/${tr.album!.id}');
                  }
                },
                borderRadius: MyWaveRadius.allSm,
                pressScale: 0.95,
                enableHoverFill: false,
                child: MyWaveCoverArtwork(
                  url: tr.album?.coverUrl,
                  width: 46,
                  height: 46,
                ),
              ),
              title: Text(
                tr.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: tr.id == activeTrackId ? mw.action : mw.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                tr.artist?.name ?? 'Unknown Artist',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: mw.textSecondary, fontSize: 13),
              ),
              trailing: MyWaveCircleIconButton(
                icon: Icons.more_horiz_rounded,
                iconColor: mw.textSecondary,
                iconSize: 20,
                size: 40,
                semanticLabel: 'More options',
                onTap: () => showTrackMenuModal(context, tr),
              ),
              onTap: () {
                context.read<AudioPlayerBloc>().add(
                  PlayTrackEvent(
                    track: tr,
                    initialQueue: state.tracks,
                    context: PlaybackContext(
                      type: PlaybackContextType.search,
                      id: query,
                    ),
                  ),
                );
              },
            ),
        ],
      ],
    );
  }
}

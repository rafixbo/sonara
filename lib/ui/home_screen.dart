/// Home: online shelves first (Audius trending, Internet Archive
/// collections), continue listening, favourites and demo tracks.
/// Shelves load lazily and fail independently with retry, so one
/// unreachable source never blanks the screen.
library;

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/online.dart';
import '../state/library_service.dart';
import 'app_scope.dart';
import 'track_list_screen.dart';
import 'widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.scope});

  final AppScope scope;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<List<Track>> _trending;
  late Future<List<ArchiveItem>> _archive;
  String _genre = '';

  @override
  void initState() {
    super.initState();
    _trending = widget.scope.audius.trending(
      limit: widget.scope.store.settings.dataSaver ? 15 : 40,
    );
    _archive = widget.scope.archive.browseCollection('netlabels');
  }

  void _refresh() {
    setState(() {
      _trending = widget.scope.audius.trending(
        genre: _genre,
        limit: widget.scope.store.settings.dataSaver ? 15 : 40,
      );
      _archive = widget.scope.archive.browseCollection('netlabels');
    });
  }

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 5) return 'Still up?';
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    if (hour < 21) return 'Good evening';
    return 'Good night';
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final scheme = Theme.of(context).colorScheme;
    return RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AmbientGlow(color: scheme.primary),
          ),
          ListView(
            padding: const EdgeInsets.only(bottom: 30),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 2),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(13),
                      child: Image.asset(
                        'assets/brand/logo-512.png',
                        width: 46,
                        height: 46,
                        errorBuilder: (_, _, _) => Icon(
                          Icons.graphic_eq_rounded,
                          size: 40,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _greeting,
                            style: TextStyle(
                              fontSize: 14,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            'Sonara',
                            style: TextStyle(
                              fontSize: 31,
                              height: 1.05,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.6,
                              color: scheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                child: Text(
                  'Online MP3 with synced lyrics. No account, no video, '
                  'true-black and easy on battery.',
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              _HeroTrending(scope: scope, future: _trending),
              AnimatedBuilder(
                animation: scope.store,
                builder: (context, _) {
                  final history = scope.store.library.history;
                  final favorites = scope.store.library.favorites;
                  return Column(
                    children: [
                      if (history.isNotEmpty) ...[
                        const SectionHeader(
                          title: 'Continue listening',
                          subtitle: 'Your recent plays, on this device only',
                        ),
                        _TrackShelf(
                          scope: scope,
                          tracks: [for (final h in history.take(12)) h.track],
                        ),
                      ],
                      if (favorites.isNotEmpty) ...[
                        SectionHeader(
                          title: 'Favourites',
                          actionLabel: 'See all',
                          onAction: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => TrackListScreen(
                                scope: scope,
                                title: 'Favourites',
                                tracks: favorites,
                                artworkTrack: favorites.first,
                              ),
                            ),
                          ),
                        ),
                        _TrackShelf(
                          scope: scope,
                          tracks: favorites.take(12).toList(),
                        ),
                      ],
                    ],
                  );
                },
              ),
              const SectionHeader(
                title: 'Trending on Audius',
                subtitle: 'Artists\u2019 own uploads, streamed as MP3',
              ),
              _GenreChips(
                selected: _genre,
                onSelected: (genre) {
                  setState(() {
                    _genre = genre;
                    _trending = scope.audius.trending(
                      genre: genre,
                      limit: scope.store.settings.dataSaver ? 15 : 40,
                    );
                  });
                },
              ),
              FutureBuilder<List<Track>>(
                future: _trending,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const SkeletonRows(count: 4);
                  }
                  if (snapshot.hasError) {
                    return ErrorState(
                      message: '${snapshot.error}',
                      onRetry: _refresh,
                    );
                  }
                  final tracks = snapshot.data ?? const <Track>[];
                  if (tracks.isEmpty) {
                    return const EmptyState(
                      icon: Icons.cloud_off_rounded,
                      title: 'Nothing trending right now',
                      message: 'Try another genre or pull to refresh.',
                    );
                  }
                  return Column(
                    children: [
                      _TrackShelf(
                        scope: scope,
                        tracks: tracks.take(14).toList(),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Column(
                          children: [
                            for (var i = 0; i < tracks.take(6).length; i++)
                              Entrance(
                                index: i,
                                child: AnimatedBuilder(
                                  animation: scope.player,
                                  builder: (context, _) => TrackTile(
                                    track: tracks[i],
                                    isCurrent:
                                        scope.player.current?.id ==
                                        tracks[i].id,
                                    isPlaying: scope.player.playing,
                                    onTap: () => scope.playList(
                                      context,
                                      tracks,
                                      index: i,
                                    ),
                                    onMore: () => scope.showTrackActions(
                                      context,
                                      tracks[i],
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SectionHeader(
                title: 'Internet Archive',
                subtitle: 'Free MP3 collections, public domain and CC',
              ),
              _CollectionChips(scope: scope),
              FutureBuilder<List<ArchiveItem>>(
                future: _archive,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const SkeletonRows(count: 4);
                  }
                  if (snapshot.hasError) {
                    return ErrorState(
                      message: '${snapshot.error}',
                      onRetry: _refresh,
                    );
                  }
                  final items = snapshot.data ?? const <ArchiveItem>[];
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Column(
                      children: [
                        for (var i = 0; i < items.take(8).length; i++)
                          Entrance(
                            index: i,
                            child: _ArchiveItemTile(
                              scope: scope,
                              item: items[i],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
              const SectionHeader(
                title: 'Demo tracks',
                subtitle: 'Original songs with synced lyrics, built in',
              ),
              _TrackShelf(scope: scope, tracks: demoTracks()),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrackShelf extends StatelessWidget {
  const _TrackShelf({required this.scope, required this.tracks});

  final AppScope scope;
  final List<Track> tracks;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 232,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: tracks.length,
        itemBuilder: (context, index) => Entrance(
          index: index,
          child: ShelfCard(
            track: tracks[index],
            onTap: () => scope.playList(context, tracks, index: index),
          ),
        ),
      ),
    );
  }
}

class _GenreChips extends StatelessWidget {
  const _GenreChips({required this.selected, required this.onSelected});

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final genres = ['', ...audiusGenres];
    return SizedBox(
      height: 46,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: genres.length,
        itemBuilder: (context, index) {
          final genre = genres[index];
          return Padding(
            padding: const EdgeInsets.only(right: 9),
            child: ChoiceChip(
              label: Text(genre.isEmpty ? 'All' : genre),
              selected: selected == genre,
              onSelected: (_) => onSelected(genre),
            ),
          );
        },
      ),
    );
  }
}

class _CollectionChips extends StatelessWidget {
  const _CollectionChips({required this.scope});

  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 86,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: archiveCollections.length,
        itemBuilder: (context, index) {
          final collection = archiveCollections[index];
          final scheme = Theme.of(context).colorScheme;
          return Padding(
            padding: const EdgeInsets.only(right: 11),
            child: GlassSurface(
              radius: 20,
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(18),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ArchiveCollectionScreen(
                        scope: scope,
                        collectionId: collection.id,
                        label: collection.label,
                        blurb: collection.blurb,
                      ),
                    ),
                  ),
                  child: Container(
                    width: 178,
                    padding: const EdgeInsets.all(15),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          collection.label,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          collection.blurb,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.3,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ArchiveItemTile extends StatelessWidget {
  const _ArchiveItemTile({required this.scope, required this.item});

  final AppScope scope;
  final ArchiveItem item;

  @override
  Widget build(BuildContext context) {
    final pseudoTrack = Track(
      id: 'archive-item:${item.identifier}',
      title: item.title,
      artist: item.creator,
      source: TrackSource.online,
      uri: '',
      artworkUrl: item.artworkUrl,
    );
    return TrackTile(
      track: pseudoTrack,
      showSource: false,
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ArchiveItemScreen(scope: scope, item: item),
        ),
      ),
    );
  }
}

/// Browse one Archive collection.
class ArchiveCollectionScreen extends StatefulWidget {
  const ArchiveCollectionScreen({
    super.key,
    required this.scope,
    required this.collectionId,
    required this.label,
    required this.blurb,
  });

  final AppScope scope;
  final String collectionId;
  final String label;
  final String blurb;

  @override
  State<ArchiveCollectionScreen> createState() =>
      _ArchiveCollectionScreenState();
}

class _ArchiveCollectionScreenState extends State<ArchiveCollectionScreen> {
  late Future<List<ArchiveItem>> _items;

  @override
  void initState() {
    super.initState();
    _items = widget.scope.archive.browseCollection(
      widget.collectionId,
      rows: 50,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.label)),
      body: FutureBuilder<List<ArchiveItem>>(
        future: _items,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SkeletonRows(count: 8);
          }
          if (snapshot.hasError) {
            return ErrorState(
              message: '${snapshot.error}',
              onRetry: () => setState(() {
                _items = widget.scope.archive.browseCollection(
                  widget.collectionId,
                  rows: 50,
                );
              }),
            );
          }
          final items = snapshot.data ?? const <ArchiveItem>[];
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.library_music_outlined,
              title: 'Collection is empty',
              message: 'No audio items came back for this collection.',
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 28),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 2, 12, 14),
                child: Text(
                  widget.blurb,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (var i = 0; i < items.length; i++)
                Entrance(
                  index: i,
                  child: _ArchiveItemTile(scope: widget.scope, item: items[i]),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// One Archive item expanded into its MP3 tracks.
class ArchiveItemScreen extends StatefulWidget {
  const ArchiveItemScreen({super.key, required this.scope, required this.item});

  final AppScope scope;
  final ArchiveItem item;

  @override
  State<ArchiveItemScreen> createState() => _ArchiveItemScreenState();
}

class _ArchiveItemScreenState extends State<ArchiveItemScreen> {
  late Future<List<Track>> _tracks;

  @override
  void initState() {
    super.initState();
    _tracks = widget.scope.archive.tracksForItem(widget.item);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Track>>(
      future: _tracks,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.item.title)),
            body: const SkeletonRows(count: 8),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: Text(widget.item.title)),
            body: ErrorState(
              message: '${snapshot.error}',
              onRetry: () => setState(() {
                _tracks = widget.scope.archive.tracksForItem(widget.item);
              }),
            ),
          );
        }
        final tracks = snapshot.data ?? const <Track>[];
        return TrackListScreen(
          scope: widget.scope,
          title: widget.item.title,
          subtitle: widget.item.creator,
          tracks: tracks,
          artworkTrack: tracks.isEmpty ? null : tracks.first,
          emptyMessage: 'This item has no MP3 files Sonara can stream.',
        );
      },
    );
  }
}

/// Hero card: the top trending track as a full-bleed artwork
/// banner with a glass play pill — the first thing on Home.
class _HeroTrending extends StatelessWidget {
  const _HeroTrending({required this.scope, required this.future});

  final AppScope scope;
  final Future<List<Track>> future;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FutureBuilder<List<Track>>(
      future: future,
      builder: (context, snapshot) {
        final tracks = snapshot.data ?? const <Track>[];
        if (tracks.isEmpty) return const SizedBox.shrink();
        final track = tracks.first;
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 4),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(28),
              onTap: () => scope.playList(context, tracks, index: 0),
              child: Container(
                height: 196,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.10),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: 0.22),
                      blurRadius: 34,
                      offset: const Offset(0, 14),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (track.artworkUrl != null &&
                          track.artworkUrl!.startsWith('http'))
                        Image.network(
                          track.artworkUrl!,
                          fit: BoxFit.cover,
                          cacheWidth: 900,
                          errorBuilder: (_, _, _) =>
                              ColoredBox(color: scheme.surfaceContainerHigh),
                        )
                      else
                        ColoredBox(color: scheme.surfaceContainerHigh),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.05),
                              Colors.black.withValues(alpha: 0.82),
                            ],
                            stops: const [0.35, 1.0],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 20,
                        right: 20,
                        bottom: 18,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'TRENDING NOW',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 2.0,
                                      color: scheme.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    track.title,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      height: 1.12,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: -0.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    track.artist,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: Colors.white.withValues(
                                        alpha: 0.78,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 14),
                            GlassSurface(
                              radius: 999,
                              blur: false,
                              tint: scheme.primary.withValues(alpha: 0.85),
                              child: const Padding(
                                padding: EdgeInsets.all(14),
                                child: Icon(
                                  Icons.play_arrow_rounded,
                                  size: 30,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Search across online sources and the local library in one box,
/// with debouncing so typing never spams the network (battery).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../core/library.dart';
import '../core/models.dart';
import '../core/online.dart';
import '../state/library_service.dart';
import 'app_scope.dart';
import 'home_screen.dart';
import 'widgets.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key, required this.scope});

  final AppScope scope;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  Timer? _debounce;
  String _query = '';
  bool _loading = false;
  String? _audiusError;
  String? _archiveError;
  List<Track> _audius = const [];
  List<ArchiveItem> _archive = const [];

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  int _searchGeneration = 0;

  void _onChanged(String value) {
    _debounce?.cancel();
    if (value.trim().length < 2) {
      _searchGeneration++;
      setState(() {
        _query = value.trim();
        _audius = const [];
        _archive = const [];
        _loading = false;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () {
      final query = value.trim();
      setState(() => _query = query);
      if (query.length >= 2) _search(query);
    });
  }

  Future<void> _search(String query) async {
    final generation = ++_searchGeneration;
    setState(() {
      _loading = true;
      _audiusError = null;
      _archiveError = null;
    });
    final audiusFuture = widget.scope.audius
        .search(query)
        .then((value) {
          if (generation == _searchGeneration) _audius = value;
        })
        .catchError((Object error) {
          if (generation == _searchGeneration) {
            _audiusError = '$error';
            _audius = const [];
          }
        });
    final archiveFuture = widget.scope.archive
        .search(query)
        .then((value) {
          if (generation == _searchGeneration) _archive = value;
        })
        .catchError((Object error) {
          if (generation == _searchGeneration) {
            _archiveError = '$error';
            _archive = const [];
          }
        });
    await Future.wait([audiusFuture, archiveFuture]);
    if (mounted && generation == _searchGeneration) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final localMatches = _query.isEmpty
        ? const <Track>[]
        : searchTracks([
            ...scope.store.library.localTracks,
            ...demoTracks(),
          ], _query);
    return ListView(
      padding: const EdgeInsets.only(bottom: 30),
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 18, 20, 4),
          child: Text(
            'Search',
            style: TextStyle(
              fontSize: 34,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 2, 20, 6),
          child: Text(
            'Online MP3 and your library, one box.',
            style: TextStyle(
              fontSize: 14,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
          child: TextField(
            controller: _controller,
            onChanged: _onChanged,
            textInputAction: TextInputAction.search,
            onSubmitted: (value) {
              final query = value.trim();
              setState(() => _query = query);
              if (query.length >= 2) _search(query);
            },
            decoration: InputDecoration(
              hintText: 'Songs, artists, albums...',
              filled: true,
              fillColor: Theme.of(context).colorScheme.surfaceContainerHigh
                  .withValues(alpha: 0.75),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.primary,
                  width: 1.6,
                ),
              ),
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _controller.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () {
                        _debounce?.cancel();
                        _searchGeneration++;
                        _controller.clear();
                        setState(() {
                          _query = '';
                          _audius = const [];
                          _archive = const [];
                          _loading = false;
                        });
                      },
                    ),
            ),
          ),
        ),
        if (_query.isEmpty) ...[
          const SectionHeader(
            title: 'Try these',
            subtitle: 'Searches that find playable songs',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(
              spacing: 9,
              runSpacing: 9,
              children: [
                for (final suggestion in const [
                  'Nilche Tara',
                  'Adho Raat',
                  'lofi',
                  'Arnob',
                  'jazz piano',
                  'synthwave',
                  'acoustic cover',
                  'Rabindra Sangeet',
                ])
                  ActionChip(
                    label: Text(suggestion),
                    avatar: const Icon(Icons.trending_up_rounded, size: 17),
                    onPressed: () {
                      _controller.text = suggestion;
                      setState(() => _query = suggestion);
                      _search(suggestion);
                    },
                  ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 26),
            child: EmptyState(
              icon: Icons.search_rounded,
              title: 'Find your next song',
              message:
                  'Search Audius and the Internet Archive online, plus '
                  'your own MP3 library — all from one box.',
            ),
          ),
        ] else if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: SkeletonRows(count: 7),
          )
        else ...[
          if (localMatches.isNotEmpty) ...[
            const SectionHeader(title: 'In your library'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  for (var i = 0; i < localMatches.length; i++)
                    TrackTile(
                      track: localMatches[i],
                      isCurrent: scope.player.current?.id == localMatches[i].id,
                      isPlaying: scope.player.playing,
                      onTap: () =>
                          scope.playList(context, localMatches, index: i),
                      onMore: () =>
                          scope.showTrackActions(context, localMatches[i]),
                    ),
                ],
              ),
            ),
          ],
          const SectionHeader(
            title: 'Audius',
            subtitle: 'Online MP3 from independent artists',
          ),
          if (_audiusError != null)
            ErrorState(message: _audiusError!, onRetry: () => _search(_query))
          else if (_audius.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 22, vertical: 8),
              child: Text(
                'Not in the free online catalogue. Sonara only lists '
                'songs it can legally stream — try a shorter title or '
                'a different spelling.',
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  for (var i = 0; i < _audius.length; i++)
                    Entrance(
                      index: i,
                      child: TrackTile(
                        track: _audius[i],
                        isCurrent: scope.player.current?.id == _audius[i].id,
                        isPlaying: scope.player.playing,
                        onTap: () => scope.playList(context, _audius, index: i),
                        onMore: () =>
                            scope.showTrackActions(context, _audius[i]),
                      ),
                    ),
                ],
              ),
            ),
          const SectionHeader(
            title: 'Internet Archive',
            subtitle: 'Free MP3 collections',
          ),
          if (_archiveError != null)
            ErrorState(message: _archiveError!, onRetry: () => _search(_query))
          else if (_archive.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 22, vertical: 8),
              child: Text('No Archive matches for this search.'),
            )
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Column(
                children: [
                  for (var i = 0; i < _archive.length; i++)
                    Entrance(
                      index: i,
                      child: TrackTile(
                        track: Track(
                          id: 'archive-item:${_archive[i].identifier}',
                          title: _archive[i].title,
                          artist: _archive[i].creator,
                          source: TrackSource.online,
                          uri: '',
                          artworkUrl: _archive[i].artworkUrl,
                        ),
                        showSource: false,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => ArchiveItemScreen(
                              scope: scope,
                              item: _archive[i],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

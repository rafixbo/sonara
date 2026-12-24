/// Library: local MP3 import, songs/albums/artists, playlists,
/// favourites and history — segmented with animated transitions.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/library.dart';
import '../core/models.dart';
import '../state/library_service.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'track_actions.dart';
import 'track_list_screen.dart';
import 'widgets.dart';

class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.scope});

  final AppScope scope;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  int _segment = 0;
  LibrarySort _sort = LibrarySort.titleAsc;
  bool _importing = false;

  Future<void> _import() async {
    setState(() => _importing = true);
    try {
      final outcome = await widget.scope.libraryService.pickAndImport();
      final added = await widget.scope.store.addLocalTracks(outcome.tracks);
      if (!mounted) return;
      showSonaraSnack(
        context,
        added == 0
            ? 'No new MP3 files added'
            : 'Imported $added MP3 file${added == 1 ? '' : 's'}'
                '${outcome.skipped > 0 ? ' (${outcome.skipped} skipped)' : ''}',
      );
    } on Object catch (error) {
      if (mounted) showSonaraSnack(context, 'Import failed: $error');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    return AnimatedBuilder(
      animation: scope.store,
      builder: (context, _) {
        final library = scope.store.library;
        final local = sortTracks(library.localTracks, _sort);
        return ListView(
          padding: const EdgeInsets.only(bottom: 30),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Library',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.6,
                      ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _importing ? null : _import,
                    icon: _importing
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        : const Icon(Icons.add_rounded),
                    label: const Text('Import MP3'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Songs')),
                    ButtonSegment(value: 1, label: Text('Albums')),
                    ButtonSegment(value: 2, label: Text('Artists')),
                    ButtonSegment(value: 3, label: Text('Playlists')),
                    ButtonSegment(value: 4, label: Text('Favourites')),
                    ButtonSegment(value: 5, label: Text('History')),
                  ],
                  selected: {_segment},
                  onSelectionChanged: (selection) {
                    HapticFeedback.selectionClick();
                    setState(() => _segment = selection.first);
                  },
                ),
              ),
            ),
            AnimatedSwitcher(
              duration: Motion.standard,
              switchInCurve: Motion.easeOut,
              switchOutCurve: Motion.easeOut,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.03, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey(_segment),
                child: switch (_segment) {
                  0 => _songs(context, local),
                  1 => _groups(context, groupByAlbum(local), 'Album'),
                  2 => _groups(context, groupByArtist(local), 'Artist'),
                  3 => _playlists(context),
                  4 => _trackColumn(
                      context,
                      library.favorites,
                      emptyTitle: 'No favourites yet',
                      emptyMessage:
                          'Tap the heart on any song and it will live here.',
                    ),
                  _ => _trackColumn(
                      context,
                      [for (final h in library.history) h.track],
                      emptyTitle: 'No history yet',
                      emptyMessage:
                          'Songs you play will appear here, stored only '
                          'on this device.',
                    ),
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _songs(BuildContext context, List<Track> local) {
    final scope = widget.scope;
    if (local.isEmpty) {
      return Column(
        children: [
          EmptyState(
            icon: Icons.library_music_outlined,
            title: 'Your MP3 library is empty',
            message:
                'Import MP3 files from this device. Tags, cover art and '
                'embedded lyrics come with them; sidecar .lrc files are '
                'picked up too.',
            actionLabel: 'Import MP3 files',
            onAction: _import,
          ),
          const SectionHeader(
            title: 'Try the demo tracks',
            subtitle: 'Original songs with synced lyrics',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              children: [
                for (var i = 0; i < demoTracks().length; i++)
                  TrackTile(
                    track: demoTracks()[i],
                    isCurrent:
                        scope.player.current?.id == demoTracks()[i].id,
                    isPlaying: scope.player.playing,
                    onTap: () =>
                        scope.playList(context, demoTracks(), index: i),
                    onMore: () =>
                        scope.showTrackActions(context, demoTracks()[i]),
                  ),
              ],
            ),
          ),
        ],
      );
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${local.length} songs on this device',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              DropdownButton<LibrarySort>(
                value: _sort,
                underline: const SizedBox.shrink(),
                items: [
                  for (final sort in LibrarySort.values)
                    DropdownMenuItem(value: sort, child: Text(sort.label)),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _sort = value);
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Column(
            children: [
              for (var i = 0; i < local.length; i++)
                Entrance(
                  index: i,
                  child: AnimatedBuilder(
                    animation: scope.player,
                    builder: (context, _) => TrackTile(
                      track: local[i],
                      isCurrent: scope.player.current?.id == local[i].id,
                      isPlaying: scope.player.playing,
                      onTap: () => scope.playList(context, local, index: i),
                      onMore: () => scope.showTrackActions(context, local[i]),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _groups(
    BuildContext context,
    Map<String, List<Track>> groups,
    String kind,
  ) {
    final scope = widget.scope;
    if (groups.isEmpty) {
      return EmptyState(
        icon: Icons.album_outlined,
        title: 'No ${kind.toLowerCase()}s yet',
        message: 'Import MP3 files and they will be grouped here.',
        actionLabel: 'Import MP3 files',
        onAction: _import,
      );
    }
    final entries = groups.entries.toList();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 14,
          crossAxisSpacing: 14,
          childAspectRatio: 0.72,
        ),
        itemCount: entries.length,
        itemBuilder: (context, index) {
          final entry = entries[index];
          final scheme = Theme.of(context).colorScheme;
          return Entrance(
            index: index,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TrackListScreen(
                      scope: scope,
                      title: entry.key,
                      subtitle: kind,
                      tracks: entry.value,
                      artworkTrack: entry.value.first,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, constraints) => Artwork(
                        track: entry.value.first,
                        size: constraints.maxWidth,
                        radius: 16,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      entry.key,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        height: 1.2,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      '${entry.value.length} songs',
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _playlists(BuildContext context) {
    final scope = widget.scope;
    final playlists = scope.store.library.playlists;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${playlists.length} playlists',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () async {
                  final name = await promptText(
                    context,
                    title: 'New playlist',
                    hint: 'Playlist name',
                  );
                  if (name != null && name.trim().isNotEmpty) {
                    await scope.store.createPlaylist(name);
                  }
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('New'),
              ),
            ],
          ),
        ),
        if (playlists.isEmpty)
          const EmptyState(
            icon: Icons.queue_music_rounded,
            title: 'No playlists yet',
            message:
                'Create one, then add online or local songs from any '
                'track menu.',
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Column(
              children: [
                for (var i = 0; i < playlists.length; i++)
                  Entrance(
                    index: i,
                    child: ListTile(
                      minTileHeight: 72,
                      leading: playlists[i].tracks.isEmpty
                          ? Container(
                              width: 54,
                              height: 54,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: const Icon(Icons.queue_music_rounded),
                            )
                          : Artwork(
                              track: playlists[i].tracks.first,
                              size: 54,
                              radius: 13,
                            ),
                      title: Text(
                        playlists[i].name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle:
                          Text('${playlists[i].tracks.length} tracks'),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) async {
                          if (value == 'rename') {
                            final name = await promptText(
                              context,
                              title: 'Rename playlist',
                              hint: 'Playlist name',
                              initial: playlists[i].name,
                            );
                            if (name != null && name.trim().isNotEmpty) {
                              await scope.store
                                  .renamePlaylist(playlists[i].id, name);
                            }
                          } else if (value == 'delete') {
                            await scope.store.deletePlaylist(playlists[i].id);
                            if (context.mounted) {
                              showSonaraSnack(context, 'Playlist deleted');
                            }
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'rename',
                            child: Text('Rename'),
                          ),
                          PopupMenuItem(
                            value: 'delete',
                            child: Text('Delete'),
                          ),
                        ],
                      ),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => TrackListScreen(
                            scope: scope,
                            title: playlists[i].name,
                            subtitle: 'Playlist',
                            tracks: playlists[i].tracks,
                            artworkTrack: playlists[i].tracks.isEmpty
                                ? null
                                : playlists[i].tracks.first,
                            emptyMessage:
                                'Add songs from any track menu.',
                            onRemove: (track) => scope.store
                                .removeFromPlaylist(playlists[i].id, track.id),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _trackColumn(
    BuildContext context,
    List<Track> tracks, {
    required String emptyTitle,
    required String emptyMessage,
  }) {
    final scope = widget.scope;
    if (tracks.isEmpty) {
      return EmptyState(
        icon: Icons.favorite_border_rounded,
        title: emptyTitle,
        message: emptyMessage,
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 0),
      child: Column(
        children: [
          for (var i = 0; i < tracks.length; i++)
            Entrance(
              index: i,
              child: TrackTile(
                track: tracks[i],
                isCurrent: scope.player.current?.id == tracks[i].id,
                isPlaying: scope.player.playing,
                onTap: () => scope.playList(context, tracks, index: i),
                onMore: () => scope.showTrackActions(context, tracks[i]),
              ),
            ),
        ],
      ),
    );
  }
}

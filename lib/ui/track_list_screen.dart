/// Generic track-list screen used for playlists, albums, artists,
/// favourites, history and online collection items.
library;

import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/models.dart';
import 'app_scope.dart';
import 'mini_player.dart';
import 'theme.dart';
import 'widgets.dart';

class TrackListScreen extends StatelessWidget {
  const TrackListScreen({
    super.key,
    required this.scope,
    required this.title,
    required this.tracks,
    this.subtitle,
    this.artworkTrack,
    this.emptyMessage = 'No tracks here yet.',
    this.onRemove,
    this.headerAction,
  });

  final AppScope scope;
  final String title;
  final String? subtitle;
  final List<Track> tracks;
  final Track? artworkTrack;
  final String emptyMessage;

  /// Optional per-track removal (playlist/library management).
  final void Function(Track track)? onRemove;
  final Widget? headerAction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final totalMs = tracks.fold(0, (sum, t) => sum + (t.durationMs ?? 0));
    return Scaffold(
      appBar: AppBar(title: const Text('')),
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AmbientGlow(
              color: artworkTrack == null
                  ? scheme.primary
                  : artworkColor(artworkTrack!.title, scheme.brightness),
              height: 300,
            ),
          ),
          Column(
            children: [
              Expanded(
                child: tracks.isEmpty
                    ? EmptyState(
                        icon: Icons.music_off_rounded,
                        title: 'Nothing here yet',
                        message: emptyMessage,
                      )
                    : ListView(
                        padding: const EdgeInsets.only(bottom: 28),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(22, 10, 22, 6),
                            child: Row(
                              children: [
                                if (artworkTrack != null) ...[
                                  Artwork(
                                    track: artworkTrack!,
                                    size: 118,
                                    radius: 24,
                                  ),
                                  const SizedBox(width: 18),
                                ],
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 25,
                                          height: 1.12,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: -0.5,
                                          color: scheme.onSurface,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      if (subtitle != null)
                                        Text(
                                          subtitle!,
                                          style: TextStyle(
                                            fontSize: 15,
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${tracks.length} tracks'
                                        '${totalMs > 0 ? ' • ${formatDuration(Duration(milliseconds: totalMs))}' : ''}',
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          color: scheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 14),
                                      Row(
                                        children: [
                                          FilledButton.icon(
                                            onPressed: () =>
                                                scope.playList(context, tracks),
                                            icon: const Icon(
                                              Icons.play_arrow_rounded,
                                            ),
                                            label: const Text('Play'),
                                          ),
                                          const SizedBox(width: 10),
                                          OutlinedButton.icon(
                                            onPressed: () => scope.playList(
                                              context,
                                              tracks,
                                              shuffle: true,
                                            ),
                                            icon: const Icon(
                                              Icons.shuffle_rounded,
                                            ),
                                            label: const Text('Shuffle'),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (headerAction != null) headerAction!,
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          AnimatedBuilder(
                            animation: scope.player,
                            builder: (context, _) => Column(
                              children: [
                                for (var i = 0; i < tracks.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: Entrance(
                                      index: i,
                                      child: TrackTile(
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
                                        trailing: onRemove == null
                                            ? null
                                            : IconButton(
                                                tooltip: 'Remove',
                                                icon: const Icon(
                                                  Icons.remove_circle_outline,
                                                ),
                                                onPressed: () =>
                                                    onRemove!(tracks[i]),
                                              ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
              MiniPlayer(scope: scope),
            ],
          ),
        ],
      ),
    );
  }
}

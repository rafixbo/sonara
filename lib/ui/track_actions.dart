/// Track overflow actions sheet: favourite, queue, playlist,
/// lyrics, share-free details. Springy sheet, haptics, 48dp rows.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models.dart';
import 'app_scope.dart';
import 'lyrics_view.dart';
import 'widgets.dart';

Future<void> showTrackActionsSheet(
  BuildContext context,
  AppScope scope,
  Track track,
) {
  HapticFeedback.selectionClick();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      final store = scope.store;
      final scheme = Theme.of(sheetContext).colorScheme;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Artwork(track: track, size: 58, radius: 14),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          track.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: scheme.onSurface,
                          ),
                        ),
                        Text(
                          track.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _ActionTile(
                icon: store.isFavorite(track.id)
                    ? Icons.favorite_rounded
                    : Icons.favorite_border_rounded,
                label: store.isFavorite(track.id)
                    ? 'Remove from favourites'
                    : 'Add to favourites',
                onTap: () async {
                  await store.toggleFavorite(track);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                },
              ),
              _ActionTile(
                icon: Icons.playlist_play_rounded,
                label: 'Play next',
                onTap: () async {
                  await scope.player.playNext(track);
                  if (sheetContext.mounted) {
                    Navigator.pop(sheetContext);
                    showSonaraSnack(context, 'Playing next: ${track.title}');
                  }
                },
              ),
              _ActionTile(
                icon: Icons.queue_music_rounded,
                label: 'Add to queue',
                onTap: () async {
                  await scope.player.addToQueue(track);
                  if (sheetContext.mounted) {
                    Navigator.pop(sheetContext);
                    showSonaraSnack(context, 'Added to queue');
                  }
                },
              ),
              _ActionTile(
                icon: Icons.playlist_add_rounded,
                label: 'Add to playlist',
                onTap: () {
                  Navigator.pop(sheetContext);
                  showAddToPlaylistSheet(context, scope, track);
                },
              ),
              _ActionTile(
                icon: Icons.lyrics_rounded,
                label: 'View lyrics',
                onTap: () {
                  Navigator.pop(sheetContext);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          LyricsScreen(scope: scope, track: track),
                    ),
                  );
                },
              ),
              if (track.source == TrackSource.local)
                _ActionTile(
                  icon: Icons.delete_outline_rounded,
                  label: 'Remove from library',
                  destructive: true,
                  onTap: () async {
                    await store.removeLocalTrack(track.id);
                    if (sheetContext.mounted) {
                      Navigator.pop(sheetContext);
                      showSonaraSnack(context, 'Removed from library');
                    }
                  },
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = destructive ? scheme.error : scheme.onSurface;
    return ListTile(
      minTileHeight: 54,
      leading: Icon(icon, color: destructive ? scheme.error : scheme.primary),
      title: Text(
        label,
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color),
      ),
      onTap: onTap,
    );
  }
}

Future<void> showAddToPlaylistSheet(
  BuildContext context,
  AppScope scope,
  Track track,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      final playlists = scope.store.library.playlists;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add to playlist',
                style: Theme.of(sheetContext).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              if (playlists.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 14),
                  child: Text('No playlists yet. Create your first one.'),
                ),
              for (final playlist in playlists)
                ListTile(
                  minTileHeight: 56,
                  leading: const Icon(Icons.queue_music_rounded),
                  title: Text(playlist.name),
                  subtitle: Text('${playlist.tracks.length} tracks'),
                  trailing: playlist.contains(track.id)
                      ? const Icon(Icons.check_circle_rounded)
                      : null,
                  onTap: () async {
                    final added =
                        await scope.store.addToPlaylist(playlist.id, track);
                    if (sheetContext.mounted) {
                      Navigator.pop(sheetContext);
                      showSonaraSnack(
                        context,
                        added
                            ? 'Added to ${playlist.name}'
                            : 'Already in ${playlist.name}',
                      );
                    }
                  },
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () async {
                  final name = await promptText(
                    context,
                    title: 'New playlist',
                    hint: 'Playlist name',
                  );
                  if (name == null || name.trim().isEmpty) return;
                  final playlist = await scope.store.createPlaylist(name);
                  await scope.store.addToPlaylist(playlist.id, track);
                  if (sheetContext.mounted) {
                    Navigator.pop(sheetContext);
                    showSonaraSnack(context, 'Created ${playlist.name}');
                  }
                },
                icon: const Icon(Icons.add_rounded),
                label: const Text('New playlist'),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Small text prompt dialog used for playlist names and lyrics paste.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  required String hint,
  String initial = '',
  bool multiline = false,
}) {
  final controller = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        maxLines: multiline ? 10 : 1,
        decoration: InputDecoration(hintText: hint),
        textInputAction:
            multiline ? TextInputAction.newline : TextInputAction.done,
        onSubmitted: multiline
            ? null
            : (value) => Navigator.pop(dialogContext, value),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, controller.text),
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

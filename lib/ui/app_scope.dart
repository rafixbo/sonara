/// Dependency scope passed to every screen: store, player, library
/// service and online clients. Keeps constructors honest without a
/// state-management framework.
library;

import 'package:flutter/material.dart';

import '../core/models.dart';
import '../core/online.dart';
import '../state/library_service.dart';
import '../state/player.dart';
import '../state/store.dart';
import 'track_actions.dart';
import 'widgets.dart';

class AppScope {
  AppScope({
    required this.store,
    required this.player,
    required this.libraryService,
  });

  final AppStore store;
  final PlayerController player;
  final LibraryService libraryService;
  final ArchiveApi archive = ArchiveApi();
  final AudiusApi audius = AudiusApi();

  /// Plays [tracks] from [index] and records history.
  Future<void> playList(
    BuildContext context,
    List<Track> tracks, {
    int index = 0,
    bool shuffle = false,
  }) async {
    await player.playTracks(tracks, startIndex: index, shuffle: shuffle);
    if (player.lastError != null && context.mounted) {
      showSonaraSnack(context, player.lastError!);
    }
  }

  void showTrackActions(BuildContext context, Track track) {
    showTrackActionsSheet(context, this, track);
  }
}

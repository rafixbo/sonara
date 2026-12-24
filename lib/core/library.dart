/// Library organisation: grouping, sorting, search and the portable
/// JSON backup of playlists/favourites/subscriptions/history.
library;

import 'dart:convert';

import 'models.dart';

enum LibrarySort {
  titleAsc('Title A-Z'),
  artistAsc('Artist A-Z'),
  recentlyAdded('Recently added'),
  durationAsc('Shortest first'),
  durationDesc('Longest first');

  const LibrarySort(this.label);
  final String label;
}

List<Track> sortTracks(List<Track> tracks, LibrarySort sort) {
  final result = [...tracks];
  int byTitle(Track a, Track b) =>
      a.title.toLowerCase().compareTo(b.title.toLowerCase());
  switch (sort) {
    case LibrarySort.titleAsc:
      result.sort(byTitle);
    case LibrarySort.artistAsc:
      result.sort((a, b) {
        final artist =
            a.artist.toLowerCase().compareTo(b.artist.toLowerCase());
        return artist != 0 ? artist : byTitle(a, b);
      });
    case LibrarySort.recentlyAdded:
      result.sort((a, b) => b.addedAt.compareTo(a.addedAt));
    case LibrarySort.durationAsc:
      result.sort(
        (a, b) => (a.durationMs ?? 0).compareTo(b.durationMs ?? 0),
      );
    case LibrarySort.durationDesc:
      result.sort(
        (a, b) => (b.durationMs ?? 0).compareTo(a.durationMs ?? 0),
      );
  }
  return result;
}

List<Track> searchTracks(List<Track> tracks, String query) =>
    tracks.where((t) => t.matches(query)).toList();

/// Groups tracks by album (empty album becomes "Unknown album"),
/// albums sorted by name, tracks by title inside each album.
Map<String, List<Track>> groupByAlbum(List<Track> tracks) {
  final groups = <String, List<Track>>{};
  for (final track in tracks) {
    final key = track.album.trim().isEmpty ? 'Unknown album' : track.album;
    groups.putIfAbsent(key, () => []).add(track);
  }
  final keys = groups.keys.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return {
    for (final key in keys) key: sortTracks(groups[key]!, LibrarySort.titleAsc),
  };
}

/// Groups tracks by artist (empty artist becomes "Unknown artist").
Map<String, List<Track>> groupByArtist(List<Track> tracks) {
  final groups = <String, List<Track>>{};
  for (final track in tracks) {
    final key =
        track.artist.trim().isEmpty ? 'Unknown artist' : track.artist;
    groups.putIfAbsent(key, () => []).add(track);
  }
  final keys = groups.keys.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return {
    for (final key in keys) key: sortTracks(groups[key]!, LibrarySort.titleAsc),
  };
}

/// Everything the user built up, in one portable document. Local file
/// paths are included as references; restoring on another device
/// keeps playlists/subscriptions/favourites, and local tracks whose
/// files are absent simply will not play until re-imported.
class LibraryBackup {
  LibraryBackup({
    List<Track>? localTracks,
    List<Playlist>? playlists,
    List<Track>? favorites,
    List<Subscription>? subscriptions,
    List<HistoryEntry>? history,
  })  : localTracks = localTracks ?? [],
        playlists = playlists ?? [],
        favorites = favorites ?? [],
        subscriptions = subscriptions ?? [],
        history = history ?? [];

  final List<Track> localTracks;
  final List<Playlist> playlists;
  final List<Track> favorites;
  final List<Subscription> subscriptions;
  List<HistoryEntry> history;

  static const String formatName = 'sonara-library';
  static const int formatVersion = 1;

  String encode() => jsonEncode({
        'format': formatName,
        'version': formatVersion,
        'exportedAt': DateTime.now().toIso8601String(),
        'localTracks': [for (final t in localTracks) t.toJson()],
        'playlists': [for (final p in playlists) p.toJson()],
        'favorites': [for (final t in favorites) t.toJson()],
        'subscriptions': [for (final s in subscriptions) s.toJson()],
        'history': [for (final h in history) h.toJson()],
      });

  factory LibraryBackup.decode(String source) {
    final Object? decoded;
    try {
      decoded = jsonDecode(source);
    } on FormatException {
      throw const FormatException('Not a Sonara library backup');
    }
    if (decoded is! Map || decoded['format'] != formatName) {
      throw const FormatException('Not a Sonara library backup');
    }
    final json = decoded.cast<String, Object?>();
    List<T> list<T>(
      String key,
      T Function(Map<String, Object?>) parse,
    ) {
      final raw = json[key];
      if (raw is! List) return [];
      return [
        for (final item in raw)
          if (item is Map) parse(item.cast<String, Object?>()),
      ];
    }

    return LibraryBackup(
      localTracks: list('localTracks', Track.fromJson),
      playlists: list('playlists', Playlist.fromJson),
      favorites: list('favorites', Track.fromJson),
      subscriptions: list('subscriptions', Subscription.fromJson),
      history: list('history', HistoryEntry.fromJson),
    );
  }
}

/// Merges [incoming] into [current] without duplicating ids or
/// subscription feed URLs. Returns counts of what was added.
({int tracks, int playlists, int favorites, int subscriptions}) mergeBackup(
  LibraryBackup current,
  LibraryBackup incoming,
) {
  int mergeTracks(List<Track> into, List<Track> from) {
    final known = {for (final t in into) t.id};
    var added = 0;
    for (final track in from) {
      if (known.add(track.id)) {
        into.add(track);
        added++;
      }
    }
    return added;
  }

  final tracks = mergeTracks(current.localTracks, incoming.localTracks);
  final favorites = mergeTracks(current.favorites, incoming.favorites);

  final knownPlaylists = {for (final p in current.playlists) p.id};
  var playlists = 0;
  for (final playlist in incoming.playlists) {
    if (knownPlaylists.add(playlist.id)) {
      current.playlists.add(playlist);
      playlists++;
    }
  }

  final knownFeeds = {for (final s in current.subscriptions) s.feedUrl};
  var subscriptions = 0;
  for (final sub in incoming.subscriptions) {
    if (knownFeeds.add(sub.feedUrl)) {
      current.subscriptions.add(sub);
      subscriptions++;
    }
  }

  final knownHistory = {for (final h in current.history) h.track.id};
  for (final entry in incoming.history) {
    if (knownHistory.add(entry.track.id)) current.history.add(entry);
  }
  current.history.sort((a, b) => b.playedAt.compareTo(a.playedAt));

  return (
    tracks: tracks,
    playlists: playlists,
    favorites: favorites,
    subscriptions: subscriptions,
  );
}

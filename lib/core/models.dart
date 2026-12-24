/// Core data model: one playable item type for local MP3 files, online MP3
/// tracks and bundled demo tracks, plus playlists,
/// subscriptions and listening history.
library;

import 'dart:convert';
import 'dart:math';

/// Where a playable item comes from.
enum TrackSource {
  local('Local'),
  online('Online'),
  demo('Demo');

  const TrackSource(this.label);
  final String label;

  static TrackSource fromName(String? name) => TrackSource.values.firstWhere(
        (s) => s.name == name,
        orElse: () => TrackSource.local,
      );
}

String newId([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(12, (_) => rng.nextInt(256));
  return base64Url.encode(bytes).replaceAll('=', '');
}

/// A single playable item, whatever its source.
class Track {
  Track({
    required this.id,
    required this.title,
    required this.artist,
    required this.source,
    required this.uri,
    this.album = '',
    this.artworkUrl,
    this.durationMs,
    this.genre = '',
    this.country = '',
    this.bitrateKbps,
    this.codec = '',
    this.description = '',
    this.publishedAt,
    this.lyrics = '',
    this.isLive = false,
    DateTime? addedAt,
  }) : addedAt = addedAt ?? DateTime.now();

  final String id;
  String title;
  String artist;
  String album;
  final TrackSource source;

  /// File path (local/demo asset path) or online MP3 stream URL.
  final String uri;
  String? artworkUrl;
  int? durationMs;
  String genre;
  String country;
  int? bitrateKbps;
  String codec;
  String description;
  DateTime? publishedAt;
  String lyrics;

  /// True for live streams (no seek, no duration).
  bool isLive;
  final DateTime addedAt;

  String get subtitle {
    final parts = <String>[
      if (artist.isNotEmpty) artist,
      if (album.isNotEmpty) album,
      if (country.isNotEmpty) country,
    ];
    return parts.join(' • ');
  }

  bool matches(String query) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return title.toLowerCase().contains(needle) ||
        artist.toLowerCase().contains(needle) ||
        album.toLowerCase().contains(needle) ||
        genre.toLowerCase().contains(needle) ||
        country.toLowerCase().contains(needle);
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'artist': artist,
        'album': album,
        'source': source.name,
        'uri': uri,
        'artworkUrl': artworkUrl,
        'durationMs': durationMs,
        'genre': genre,
        'country': country,
        'bitrateKbps': bitrateKbps,
        'codec': codec,
        'description': description,
        'publishedAt': publishedAt?.toIso8601String(),
        'lyrics': lyrics,
        'isLive': isLive,
        'addedAt': addedAt.toIso8601String(),
      };

  factory Track.fromJson(Map<String, Object?> json) => Track(
        id: json['id'] as String? ?? newId(),
        title: json['title'] as String? ?? 'Untitled',
        artist: json['artist'] as String? ?? '',
        album: json['album'] as String? ?? '',
        source: TrackSource.fromName(json['source'] as String?),
        uri: json['uri'] as String? ?? '',
        artworkUrl: json['artworkUrl'] as String?,
        durationMs: (json['durationMs'] as num?)?.toInt(),
        genre: json['genre'] as String? ?? '',
        country: json['country'] as String? ?? '',
        bitrateKbps: (json['bitrateKbps'] as num?)?.toInt(),
        codec: json['codec'] as String? ?? '',
        description: json['description'] as String? ?? '',
        publishedAt: DateTime.tryParse(json['publishedAt'] as String? ?? ''),
        lyrics: json['lyrics'] as String? ?? '',
        isLive: json['isLive'] as bool? ?? false,
        addedAt: DateTime.tryParse(json['addedAt'] as String? ?? ''),
      );
}

/// A user playlist: an ordered list of track snapshots, so online tracks can sit next to local files.
class Playlist {
  Playlist({
    required this.id,
    required this.name,
    List<Track>? tracks,
    DateTime? createdAt,
  })  : tracks = tracks ?? [],
        createdAt = createdAt ?? DateTime.now();

  final String id;
  String name;
  final List<Track> tracks;
  final DateTime createdAt;

  int get totalDurationMs =>
      tracks.fold(0, (sum, t) => sum + (t.durationMs ?? 0));

  bool contains(String trackId) => tracks.any((t) => t.id == trackId);

  /// Adds [track]; returns false when it is already present.
  bool add(Track track) {
    if (contains(track.id)) return false;
    tracks.add(track);
    return true;
  }

  void move(int from, int to) {
    if (from < 0 || from >= tracks.length) return;
    final target = to.clamp(0, tracks.length - 1);
    final track = tracks.removeAt(from);
    tracks.insert(target, track);
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': name,
        'createdAt': createdAt.toIso8601String(),
        'tracks': [for (final t in tracks) t.toJson()],
      };

  factory Playlist.fromJson(Map<String, Object?> json) => Playlist(
        id: json['id'] as String? ?? newId(),
        name: json['name'] as String? ?? 'Playlist',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
        tracks: [
          for (final raw in (json['tracks'] as List? ?? const []))
            Track.fromJson((raw as Map).cast<String, Object?>()),
        ],
      );
}

/// A followed online collection or artist.
class Subscription {
  Subscription({
    required this.id,
    required this.title,
    required this.kind,
    required this.feedUrl,
    this.artworkUrl,
    this.author = '',
    DateTime? followedAt,
    this.lastCheckedAt,
  }) : followedAt = followedAt ?? DateTime.now();

  final String id;
  String title;

  /// 'collection' or 'artist'.
  final String kind;

  /// Source identifier: collection id or artist name.
  final String feedUrl;
  String? artworkUrl;
  String author;
  final DateTime followedAt;
  DateTime? lastCheckedAt;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'kind': kind,
        'feedUrl': feedUrl,
        'artworkUrl': artworkUrl,
        'author': author,
        'followedAt': followedAt.toIso8601String(),
        'lastCheckedAt': lastCheckedAt?.toIso8601String(),
      };

  factory Subscription.fromJson(Map<String, Object?> json) => Subscription(
        id: json['id'] as String? ?? newId(),
        title: json['title'] as String? ?? 'Untitled',
        kind: json['kind'] as String? ?? 'collection',
        feedUrl: json['feedUrl'] as String? ?? '',
        artworkUrl: json['artworkUrl'] as String?,
        author: json['author'] as String? ?? '',
        followedAt: DateTime.tryParse(json['followedAt'] as String? ?? ''),
        lastCheckedAt:
            DateTime.tryParse(json['lastCheckedAt'] as String? ?? ''),
      );
}

/// One entry in listening history.
class HistoryEntry {
  HistoryEntry({required this.track, DateTime? playedAt, this.playCount = 1})
      : playedAt = playedAt ?? DateTime.now();

  final Track track;
  DateTime playedAt;
  int playCount;

  Map<String, Object?> toJson() => {
        'track': track.toJson(),
        'playedAt': playedAt.toIso8601String(),
        'playCount': playCount,
      };

  factory HistoryEntry.fromJson(Map<String, Object?> json) => HistoryEntry(
        track: Track.fromJson(
          (json['track'] as Map).cast<String, Object?>(),
        ),
        playedAt: DateTime.tryParse(json['playedAt'] as String? ?? ''),
        playCount: (json['playCount'] as num?)?.toInt() ?? 1,
      );
}

/// Records a play: most recent first, one entry per track, capped.
List<HistoryEntry> recordPlayInHistory(
  List<HistoryEntry> history,
  Track track, {
  DateTime? at,
  int cap = 100,
}) {
  final now = at ?? DateTime.now();
  final existing = history.where((e) => e.track.id == track.id).firstOrNull;
  final result = <HistoryEntry>[
    HistoryEntry(
      track: track,
      playedAt: now,
      playCount: (existing?.playCount ?? 0) + 1,
    ),
    ...history.where((e) => e.track.id != track.id),
  ];
  return result.length > cap ? result.sublist(0, cap) : result;
}

/// Legal online MP3 sources that work without keys or accounts:
///
/// * Internet Archive audio collections — public APIs
///   (advancedsearch + metadata), direct MP3 files from
///   archive.org. Content is public-domain / Creative Commons /
///   community-uploaded audio.
/// * Audius — open music platform API (discovery node, app name
///   only, no secret). Streams are the artists' own uploads.
///
/// Both are plain HTTPS JSON; failures surface as [OnlineException]
/// with a user-readable message and never block local playback.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

class OnlineException implements Exception {
  const OnlineException(this.message);
  final String message;
  @override
  String toString() => message;
}

const String _userAgent =
    'Sonara/1.0 (open-source MP3 player; https://github.com/rafixbo/sonara)';

Future<String> _getJson(
  http.Client client,
  Uri uri,
  String what,
) async {
  final http.Response response;
  try {
    response = await client
        .get(uri, headers: {'User-Agent': _userAgent})
        .timeout(const Duration(seconds: 20));
  } on Object {
    throw OnlineException('Could not reach $what. Check your connection.');
  }
  if (response.statusCode != 200) {
    throw OnlineException('$what error (${response.statusCode}).');
  }
  return utf8.decode(response.bodyBytes, allowMalformed: true);
}

// ---------------------------------------------------------------------
// Internet Archive
// ---------------------------------------------------------------------

/// Curated Archive collections with strong MP3 coverage.
const List<({String id, String label, String blurb})> archiveCollections = [
  (
    id: 'netlabels',
    label: 'Netlabels',
    blurb: 'Free releases from independent netlabels',
  ),
  (
    id: 'audio_music',
    label: 'Music',
    blurb: 'Community music uploads',
  ),
  (
    id: 'opensource_audio',
    label: 'Open Source Audio',
    blurb: 'Freely licensed audio',
  ),
  (
    id: '78rpm',
    label: '78 RPM Records',
    blurb: 'Digitised shellac discs, public domain',
  ),
  (
    id: 'librivoxaudio',
    label: 'LibriVox',
    blurb: 'Free public-domain audiobooks',
  ),
];

class ArchiveApi {
  ArchiveApi({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  /// Searches audio items. Returns item-level results; call
  /// [tracksForItem] to expand an item into its MP3 files.
  Future<List<ArchiveItem>> search(
    String query, {
    String? collection,
    int rows = 30,
    String sort = 'downloads desc',
  }) async {
    final terms = <String>[
      'mediatype:audio',
      if (collection != null && collection.isNotEmpty)
        'collection:$collection',
      if (query.trim().isNotEmpty) '(${query.trim()})',
    ];
    final uri = Uri.https('archive.org', '/advancedsearch.php', {
      'q': terms.join(' AND '),
      'fl[]': ['identifier', 'title', 'creator', 'downloads', 'date'],
      'sort[]': [sort],
      'rows': '$rows',
      'output': 'json',
    });
    final body = await _getJson(_client, uri, 'Internet Archive');
    return parseArchiveSearch(body);
  }

  /// Popular items in a collection (home/browse shelves).
  Future<List<ArchiveItem>> browseCollection(
    String collection, {
    int rows = 30,
  }) =>
      search('', collection: collection, rows: rows);

  /// Expands one item into playable MP3 tracks via the metadata API.
  Future<List<Track>> tracksForItem(ArchiveItem item) async {
    final uri = Uri.https('archive.org', '/metadata/${item.identifier}');
    final body = await _getJson(_client, uri, 'Internet Archive');
    return parseArchiveMetadata(body, item: item);
  }
}

class ArchiveItem {
  const ArchiveItem({
    required this.identifier,
    required this.title,
    required this.creator,
    this.downloads = 0,
    this.date = '',
  });

  final String identifier;
  final String title;
  final String creator;
  final int downloads;
  final String date;

  String get artworkUrl =>
      'https://archive.org/services/img/$identifier';
}

List<ArchiveItem> parseArchiveSearch(String body) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    throw const OnlineException('Internet Archive sent unreadable data.');
  }
  if (decoded is! Map) {
    throw const OnlineException('Internet Archive sent unexpected data.');
  }
  final docs = (decoded['response'] as Map?)?['docs'];
  if (docs is! List) return const [];
  final items = <ArchiveItem>[];
  for (final raw in docs) {
    if (raw is! Map) continue;
    final json = raw.cast<String, Object?>();
    final identifier = (json['identifier'] as String? ?? '').trim();
    if (identifier.isEmpty) continue;
    String textOf(Object? value) => switch (value) {
          String s => s.trim(),
          List l => l.map((e) => '$e').join(', '),
          _ => '',
        };
    items.add(
      ArchiveItem(
        identifier: identifier,
        title: textOf(json['title']).isEmpty
            ? identifier
            : textOf(json['title']),
        creator: textOf(json['creator']),
        downloads: (json['downloads'] as num?)?.toInt() ?? 0,
        date: textOf(json['date']),
      ),
    );
  }
  return items;
}

/// Picks MP3 files out of an item's metadata, preferring the
/// highest-quality MP3 per track name and skipping samples/previews
/// when full tracks exist.
List<Track> parseArchiveMetadata(String body, {required ArchiveItem item}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    throw const OnlineException('Internet Archive sent unreadable data.');
  }
  if (decoded is! Map) {
    throw const OnlineException('Internet Archive sent unexpected data.');
  }
  final files = decoded['files'];
  if (files is! List) return const [];

  final mp3s = <Map<String, Object?>>[];
  for (final raw in files) {
    if (raw is! Map) continue;
    final file = raw.cast<String, Object?>();
    final name = (file['name'] as String? ?? '').trim();
    if (!name.toLowerCase().endsWith('.mp3')) continue;
    mp3s.add(file);
  }
  if (mp3s.isEmpty) return const [];

  // Prefer non-sample files when both exist.
  final full = mp3s.where((f) {
    final name = (f['name'] as String).toLowerCase();
    return !name.contains('_sample') && !name.contains('preview');
  }).toList();
  final chosen = full.isNotEmpty ? full : mp3s;

  // One file per base name, largest (best quality) wins.
  final byBase = <String, Map<String, Object?>>{};
  for (final file in chosen) {
    final name = file['name'] as String;
    final base = name
        .toLowerCase()
        .replaceAll(RegExp(r'(_vbr|_128kb|_64kb|_256kb|_320kb)?\.mp3$'), '');
    final size = int.tryParse('${file['size'] ?? 0}') ?? 0;
    final existing = byBase[base];
    final existingSize =
        existing == null ? -1 : int.tryParse('${existing['size'] ?? 0}') ?? 0;
    if (size > existingSize) byBase[base] = file;
  }

  final tracks = <Track>[];
  for (final file in byBase.values) {
    final name = file['name'] as String;
    final title = (file['title'] as String? ?? '').trim();
    final length = double.tryParse('${file['length'] ?? ''}');
    tracks.add(
      Track(
        id: 'archive:${item.identifier}/$name',
        title: title.isNotEmpty
            ? title
            : name
                .split('/')
                .last
                .replaceAll(RegExp(r'\.mp3$', caseSensitive: false), '')
                .replaceAll('_', ' '),
        artist: item.creator.isNotEmpty ? item.creator : item.title,
        album: item.title,
        source: TrackSource.online,
        uri: 'https://archive.org/download/${item.identifier}/'
            '${Uri.encodeComponent(name).replaceAll('%2F', '/')}',
        artworkUrl: item.artworkUrl,
        durationMs: length != null ? (length * 1000).round() : null,
        genre: 'Internet Archive',
      ),
    );
  }
  tracks.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  return tracks;
}

// ---------------------------------------------------------------------
// Audius
// ---------------------------------------------------------------------

class AudiusApi {
  AudiusApi({http.Client? client, this.host = defaultHost})
      : _client = client ?? http.Client();

  static const String defaultHost = 'https://discoveryprovider.audius.co';
  static const String appName = 'Sonara';

  final http.Client _client;
  final String host;

  Uri _uri(String path, Map<String, String> params) =>
      Uri.parse('$host$path').replace(
        queryParameters: {'app_name': appName, ...params},
      );

  Future<List<Track>> trending({String genre = '', int limit = 40}) async {
    final body = await _getJson(
      _client,
      _uri('/v1/tracks/trending', {
        'limit': '$limit',
        if (genre.isNotEmpty) 'genre': genre,
      }),
      'Audius',
    );
    return parseAudiusTracks(body, host: host);
  }

  Future<List<Track>> search(String query, {int limit = 40}) async {
    final body = await _getJson(
      _client,
      _uri('/v1/tracks/search', {'query': query, 'limit': '$limit'}),
      'Audius',
    );
    return parseAudiusTracks(body, host: host);
  }
}

List<Track> parseAudiusTracks(String body, {required String host}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    throw const OnlineException('Audius sent unreadable data.');
  }
  if (decoded is! Map) {
    throw const OnlineException('Audius sent unexpected data.');
  }
  final data = decoded['data'];
  if (data is! List) return const [];
  final tracks = <Track>[];
  for (final raw in data) {
    if (raw is! Map) continue;
    final json = raw.cast<String, Object?>();
    final id = (json['id'] as String? ?? '').trim();
    final title = (json['title'] as String? ?? '').trim();
    if (id.isEmpty || title.isEmpty) continue;
    if (json['is_streamable'] == false) continue;
    // Some catalogue entries carry no playable stream (the stream
    // endpoint answers 403 for them); only list tracks Audius
    // itself marks with a signed stream URL.
    final stream = (json['stream'] as Map?)?.cast<String, Object?>();
    final streamUrl = (stream?['url'] as String? ?? '').trim();
    if (streamUrl.isEmpty) continue;
    final user = (json['user'] as Map?)?.cast<String, Object?>();
    final artwork = (json['artwork'] as Map?)?.cast<String, Object?>();
    tracks.add(
      Track(
        id: 'audius:$id',
        title: title,
        artist: (user?['name'] as String? ?? '').trim(),
        album: (json['genre'] as String? ?? '').trim(),
        source: TrackSource.online,
        uri: streamUrl,
        artworkUrl: (artwork?['480x480'] as String?) ??
            (artwork?['150x150'] as String?),
        durationMs: ((json['duration'] as num?)?.toInt() ?? 0) * 1000,
        genre: (json['genre'] as String? ?? '').trim(),
        description: (json['description'] as String? ?? '').trim(),
      ),
    );
  }
  return tracks;
}

/// Audius genre chips for the browse shelf.
const List<String> audiusGenres = [
  'Electronic',
  'Hip-Hop/Rap',
  'Pop',
  'Rock',
  'Jazz',
  'Classical',
  'Lo-Fi',
  'Ambient',
  'Metal',
  'Folk',
];

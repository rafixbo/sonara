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
    'Sonara/1.2 (open-source MP3 player; https://github.com/rafixbo/sonara)';

/// User-Agent sent with playback requests too: some content nodes
/// reject unknown/empty agents, and an honest agent keeps Sonara
/// identifiable to the free services it uses.
const String sonaraUserAgent = _userAgent;

/// Fresh Audius stream endpoint for [trackId]. This resolves to a
/// healthy content node at play time. The signed creator-node URL
/// embedded in search results goes stale and its node can be dead
/// (measured 2026-12-24: "Adho Raat" signed URL answered 404 while
/// this endpoint streamed fine), so Sonara never plays the signed
/// URL directly.
String audiusStreamUrl(String trackId, {String host = AudiusApi.defaultHost}) =>
    '$host/v1/tracks/$trackId/stream?app_name=${AudiusApi.appName}';

/// The URL the player should actually open for [track] right now.
/// Audius tracks always re-resolve through the stream endpoint,
/// which also repairs favourites/history saved by older versions
/// with dead signed URLs.
String playbackUrlFor(Track track) {
  if (track.id.startsWith('audius:')) {
    return audiusStreamUrl(track.id.substring('audius:'.length));
  }
  return track.uri;
}

/// Cleans catalogue titles for display: file-name underscores,
/// bitrate tags and bracket noise from uploads.
String cleanTrackTitle(String raw) {
  var title = raw.replaceAll('_', ' ').trim();
  title = title.replaceAll(
    RegExp(
      r'\s*[\[\(](?:lyrics?|mp3[_\s]?\d+k?|\d+\s*kbps?|128k|320k)[\]\)]\s*',
      caseSensitive: false,
    ),
    ' ',
  );
  title = title.replaceAll(RegExp(r'\s+'), ' ').trim();
  return title.isEmpty ? raw.trim() : title;
}

/// Search spellings to try, best first. Bengali songs are often
/// catalogued under a different transliteration than the one typed
/// ("Tumar" vs "Tomar", "Raat a" vs "Rate"), and long phrases can
/// return nothing while the first words match ("Adho Raat a jodi
/// ghum" -> "Adho Raat"). Variants are tried until one returns
/// results, so a playable match is found instead of an empty list.
List<String> searchQueryVariants(String query) {
  final original = query.trim().replaceAll(RegExp(r'\s+'), ' ');
  if (original.isEmpty) return const [];
  const swaps = <String, String>{
    'tumar': 'tomar',
    'tomar': 'tumar',
    'raat': 'rate',
    'rat': 'raat',
    'raate': 'rate',
    'jodi': 'yodi',
    'bhalo': 'valo',
    'valo': 'bhalo',
    'shondha': 'sondha',
    'chokh': 'cokh',
    'mon': 'mone',
    'tumi': 'tume',
    'ami': 'ame',
    'kemon': 'kamon',
    'bhalobasha': 'valobasha',
    'valobasha': 'bhalobasha',
  };
  final words = original.split(' ');
  String swappedWord(String word) {
    final replacement = swaps[word.toLowerCase()];
    if (replacement == null) return word;
    if (word.isNotEmpty && word[0] == word[0].toUpperCase()) {
      return replacement[0].toUpperCase() + replacement.substring(1);
    }
    return replacement;
  }

  final swapped = [for (final word in words) swappedWord(word)].join(' ');
  final variants = <String>[];
  void add(String value) {
    final v = value.trim();
    if (v.length >= 2 && !variants.contains(v)) variants.add(v);
  }

  add(original);
  add(swapped);
  // Drop trailing words one at a time: long lyric phrases often
  // only match on their first words in these catalogues.
  for (var keep = words.length - 1; keep >= 2; keep--) {
    add(words.take(keep).join(' '));
    add(swapped.split(' ').take(keep).join(' '));
  }
  if (words.length > 2) add(words.take(2).join(' '));
  return variants;
}

Future<String> _getJson(http.Client client, Uri uri, String what) async {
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
  (id: 'audio_music', label: 'Music', blurb: 'Community music uploads'),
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
    bool tryVariants = true,
  }) async {
    final terms = <String>[
      'mediatype:audio',
      if (collection != null && collection.isNotEmpty) 'collection:$collection',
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
    final items = parseArchiveSearch(body);
    if (items.isNotEmpty ||
        collection != null ||
        query.trim().isEmpty ||
        !tryVariants) {
      return items;
    }
    // Long phrases AND-match to nothing on the Archive; retry the
    // shorter spellings before giving up.
    for (final variant in searchQueryVariants(query).skip(1)) {
      final retry = await search(
        variant,
        rows: rows,
        sort: sort,
        tryVariants: false,
      );
      if (retry.isNotEmpty) return retry;
    }
    return items;
  }

  /// Popular items in a collection (home/browse shelves).
  Future<List<ArchiveItem>> browseCollection(
    String collection, {
    int rows = 30,
  }) => search('', collection: collection, rows: rows);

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

  String get artworkUrl => 'https://archive.org/services/img/$identifier';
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

/// Playability score for one Archive MP3 derivative: higher is
/// better for a phone on mobile data. 128 kbps and VBR derivatives
/// start fast and sound good; huge originals score low; tiny
/// 64 kbps files are a fallback, not a first choice.
int archiveFileScore(Map<String, Object?> file) {
  final name = (file['name'] as String? ?? '').toLowerCase();
  final format = (file['format'] as String? ?? '').toLowerCase();
  final size = int.tryParse('${file['size'] ?? 0}') ?? 0;
  var score = 0;
  if (name.contains('_128kb') || format.contains('128kbps')) {
    score += 100;
  } else if (name.contains('_vbr') || format.contains('vbr')) {
    score += 90;
  } else if (name.contains('_64kb') || format.contains('64kbps')) {
    score += 40;
  } else if (name.contains('_256kb') || name.contains('_320kb')) {
    score += 10;
  } else {
    score += 60;
  }
  // Penalise very large files (slow first byte, heavy buffering).
  if (size > 40 * 1024 * 1024) score -= 50;
  if (size > 15 * 1024 * 1024) score -= 20;
  return score;
}

/// Picks MP3 files out of an item's metadata, preferring a
/// mobile-friendly MP3 derivative per track name and skipping
/// samples/previews when full tracks exist.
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

  // One file per base name. Prefer a mobile-friendly derivative
  // (128 kbps / VBR) over the largest file: a 320 kbps original
  // stalls on slow mobile data long before it sounds better.
  final byBase = <String, Map<String, Object?>>{};
  for (final file in chosen) {
    final name = file['name'] as String;
    final base = name.toLowerCase().replaceAll(
      RegExp(r'(_vbr|_128kb|_64kb|_256kb|_320kb)?\.mp3$'),
      '',
    );
    final existing = byBase[base];
    if (existing == null ||
        archiveFileScore(file) > archiveFileScore(existing)) {
      byBase[base] = file;
    }
  }

  final tracks = <Track>[];
  for (final file in byBase.values) {
    final name = file['name'] as String;
    final title = (file['title'] as String? ?? '').trim();
    final length = parseArchiveLength('${file['length'] ?? ''}');
    tracks.add(
      Track(
        id: 'archive:${item.identifier}/$name',
        title: cleanTrackTitle(
          title.isNotEmpty
              ? title
              : name
                    .split('/')
                    .last
                    .replaceAll(RegExp(r'\.mp3$', caseSensitive: false), ''),
        ),
        artist: item.creator.isNotEmpty ? item.creator : item.title,
        album: item.title,
        source: TrackSource.online,
        uri:
            'https://archive.org/download/${item.identifier}/'
            '${Uri.encodeComponent(name).replaceAll('%2F', '/')}',
        artworkUrl: item.artworkUrl,
        durationMs: length != null ? (length * 1000).round() : null,
        genre: 'Internet Archive',
      ),
    );
  }
  tracks.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  // Cap huge items (some expand to 100+ files): a phone queue of
  // hundreds of sources is slow to load and hard to browse.
  return tracks.take(100).toList();
}

/// Archive lengths arrive as seconds ("269.5") or clock strings
/// ("04:29" / "1:02:03"); both must parse or durations vanish.
double? parseArchiveLength(String raw) {
  final value = raw.trim();
  if (value.isEmpty) return null;
  final plain = double.tryParse(value);
  if (plain != null) return plain;
  final parts = value.split(':');
  if (parts.length < 2 || parts.length > 3) return null;
  var seconds = 0.0;
  for (final part in parts) {
    final number = double.tryParse(part.trim());
    if (number == null) return null;
    seconds = seconds * 60 + number;
  }
  return seconds;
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

  static const List<String> fallbackHosts = [
    'https://discoveryprovider2.audius.co',
    'https://discoveryprovider3.audius.co',
    'https://api.audius.co',
  ];

  /// One host down should not silence the catalogue: try the
  /// primary discovery node, then fallbacks (measured equally
  /// fast 2026-12-24).
  Future<String> _getWithFallback(
    String path,
    Map<String, String> params,
  ) async {
    Object? lastError;
    for (final candidate in [host, ...fallbackHosts]) {
      if (candidate != host && fallbackHosts.contains(host)) break;
      try {
        final uri = Uri.parse('$candidate$path')
            .replace(queryParameters: {'app_name': appName, ...params});
        return await _getJson(_client, uri, 'Audius');
      } on Object catch (error) {
        lastError = error;
      }
    }
    throw lastError ?? const OnlineException('Could not reach Audius.');
  }

  Future<List<Track>> trending({String genre = '', int limit = 40}) async {
    final body = await _getWithFallback('/v1/tracks/trending', {
      'limit': '$limit',
      if (genre.isNotEmpty) 'genre': genre,
    });
    return parseAudiusTracks(body, host: host);
  }

  Future<List<Track>> search(String query, {int limit = 40}) async {
    // Try spelling variants until one returns playable tracks:
    // "Adho Raat a jodi ghum" matches nothing, "Adho Raat" does.
    for (final variant in searchQueryVariants(query).take(4)) {
      final body = await _getWithFallback('/v1/tracks/search', {
        'query': variant,
        'limit': '$limit',
      });
      final tracks = parseAudiusTracks(body, host: host);
      if (tracks.isNotEmpty) return tracks;
    }
    return const [];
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
    final access = (json['access'] as Map?)?.cast<String, Object?>();
    if (access != null && access['stream'] == false) continue;
    // Some catalogue entries carry no playable stream (the stream
    // endpoint answers 403 for them); only list tracks Audius
    // itself marks with a stream. Playback still goes through the
    // fresh stream endpoint, never the signed node URL, which can
    // point at a dead node (measured 404, 2026-12-24).
    final stream = (json['stream'] as Map?)?.cast<String, Object?>();
    final streamUrl = (stream?['url'] as String? ?? '').trim();
    if (streamUrl.isEmpty) continue;
    final durationSeconds = (json['duration'] as num?)?.toInt() ?? 0;
    if (durationSeconds <= 0) continue;
    final user = (json['user'] as Map?)?.cast<String, Object?>();
    final artwork = (json['artwork'] as Map?)?.cast<String, Object?>();
    tracks.add(
      Track(
        id: 'audius:$id',
        title: cleanTrackTitle(title),
        artist: (user?['name'] as String? ?? '').trim(),
        // Album stays empty: storing genre here poisoned LRCLIB
        // exact matching (album_name=Hip-Hop/Rap never matches).
        album: '',
        source: TrackSource.online,
        uri: audiusStreamUrl(id, host: host),
        artworkUrl:
            (artwork?['480x480'] as String?) ??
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

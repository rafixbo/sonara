/// Synced lyrics: LRC parsing, plain-lyrics handling and the LRCLIB
/// lookup client (free, no API key; results cached by the store).
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

/// One timed lyric line.
class LyricLine {
  const LyricLine({required this.time, required this.text});

  final Duration time;
  final String text;
}

/// Parsed lyrics: either synced lines or plain text (or both).
class Lyrics {
  const Lyrics({this.synced = const [], this.plain = '', this.source = ''});

  final List<LyricLine> synced;
  final String plain;

  /// Where these came from: 'embedded', 'sidecar', 'lrclib', 'demo'.
  final String source;

  bool get hasSynced => synced.isNotEmpty;
  bool get hasPlain => plain.trim().isNotEmpty;
  bool get isEmpty => !hasSynced && !hasPlain;

  /// Index of the line active at [position], or -1 before the first.
  int activeIndexAt(Duration position) {
    if (synced.isEmpty) return -1;
    var low = 0;
    var high = synced.length - 1;
    var result = -1;
    while (low <= high) {
      final mid = (low + high) ~/ 2;
      if (synced[mid].time <= position) {
        result = mid;
        low = mid + 1;
      } else {
        high = mid - 1;
      }
    }
    return result;
  }

  Map<String, Object?> toJson() => {
    'plain': plain,
    'source': source,
    'synced': [
      for (final line in synced)
        {'ms': line.time.inMilliseconds, 'text': line.text},
    ],
  };

  factory Lyrics.fromJson(Map<String, Object?> json) => Lyrics(
    plain: json['plain'] as String? ?? '',
    source: json['source'] as String? ?? '',
    synced: [
      for (final raw in (json['synced'] as List? ?? const []))
        if (raw is Map)
          LyricLine(
            time: Duration(milliseconds: (raw['ms'] as num?)?.toInt() ?? 0),
            text: raw['text'] as String? ?? '',
          ),
    ],
  );
}

final RegExp _timestamp = RegExp(r'\[(\d{1,3}):(\d{2})(?:[.:](\d{1,3}))?\]');
final RegExp _metadata = RegExp(r'^\[([a-zA-Z#]+):(.*)\]$');

/// Parses LRC text. Supports multiple timestamps per line, the
/// `[offset:±ms]` tag, metadata tags (ignored) and unsynced lines
/// mixed in (kept as plain text). Lines are sorted by time.
Lyrics parseLrc(String source, {String origin = 'sidecar'}) {
  final lines = <LyricLine>[];
  final plainLines = <String>[];
  var offsetMs = 0;

  for (final rawLine in source.split('\n')) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final metadata = _metadata.firstMatch(line);
    if (metadata != null && !_timestamp.hasMatch(line)) {
      if (metadata.group(1)!.toLowerCase() == 'offset') {
        offsetMs = int.tryParse(metadata.group(2)!.trim()) ?? 0;
      }
      continue;
    }
    final matches = _timestamp.allMatches(line).toList();
    if (matches.isEmpty) {
      plainLines.add(line);
      continue;
    }
    final text = line.replaceAll(_timestamp, '').trim();
    for (final match in matches) {
      final minutes = int.parse(match.group(1)!);
      final seconds = int.parse(match.group(2)!);
      final fraction = match.group(3) ?? '0';
      final millis = int.parse(fraction.padRight(3, '0').substring(0, 3));
      lines.add(
        LyricLine(
          time: Duration(
            minutes: minutes,
            seconds: seconds,
            milliseconds: millis,
          ),
          text: text,
        ),
      );
    }
  }

  if (offsetMs != 0) {
    for (var i = 0; i < lines.length; i++) {
      final shifted = lines[i].time + Duration(milliseconds: offsetMs);
      lines[i] = LyricLine(
        time: shifted.isNegative ? Duration.zero : shifted,
        text: lines[i].text,
      );
    }
  }
  lines.sort((a, b) => a.time.compareTo(b.time));

  final plain = lines.isNotEmpty
      ? lines.map((l) => l.text).where((t) => t.isNotEmpty).join('\n')
      : plainLines.join('\n');
  return Lyrics(synced: lines, plain: plain, source: origin);
}

/// True when [text] looks like LRC (has at least one timestamp).
bool looksLikeLrc(String text) => _timestamp.hasMatch(text);

/// Wraps plain or LRC text from embedded tags into [Lyrics].
Lyrics lyricsFromText(String text, {String origin = 'embedded'}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return const Lyrics();
  if (looksLikeLrc(trimmed)) return parseLrc(trimmed, origin: origin);
  return Lyrics(plain: trimmed, source: origin);
}

/// Serialises synced lyrics back to LRC text.
String toLrc(Lyrics lyrics) {
  String stamp(Duration time) {
    final minutes = time.inMinutes.toString().padLeft(2, '0');
    final seconds = (time.inSeconds % 60).toString().padLeft(2, '0');
    final centis = ((time.inMilliseconds % 1000) ~/ 10).toString().padLeft(
      2,
      '0',
    );
    return '[$minutes:$seconds.$centis]';
  }

  return lyrics.synced.map((l) => '${stamp(l.time)} ${l.text}').join('\n');
}

class LyricsException implements Exception {
  const LyricsException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// LRCLIB client: free synced-lyrics database, no key required.
/// Docs: https://lrclib.net/docs
class LrclibClient {
  LrclibClient({http.Client? client, this.baseUrl = 'https://lrclib.net'})
    : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;

  static const String userAgent =
      'Sonara/1.2 (open-source MP3 player; https://github.com/rafixbo/sonara)';

  /// Exact-match lookup. Returns null when LRCLIB has no match
  /// (a normal outcome, not an error).
  Future<Lyrics?> fetch({
    required String trackName,
    required String artistName,
    String albumName = '',
    int? durationSeconds,
  }) async {
    final uri = Uri.parse('$baseUrl/api/get').replace(
      queryParameters: {
        'track_name': trackName,
        'artist_name': artistName,
        if (albumName.isNotEmpty) 'album_name': albumName,
        if (durationSeconds != null && durationSeconds > 0)
          'duration': '$durationSeconds',
      },
    );
    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: {'User-Agent': userAgent})
          .timeout(const Duration(seconds: 12));
    } on Object {
      throw const LyricsException(
        'Could not reach the lyrics service. Check your connection.',
      );
    }
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) {
      throw LyricsException('Lyrics service error (${response.statusCode}).');
    }
    return parseLrclibResponse(utf8.decode(response.bodyBytes));
  }

  /// Fuzzy search; returns the best scored match (never a
  /// first-synced-wins wrong song), else best plain.
  Future<Lyrics?> search({
    required String trackName,
    required String artistName,
    int? durationSeconds,
  }) async {
    final uri = Uri.parse('$baseUrl/api/search').replace(
      queryParameters: {
        'track_name': trackName,
        if (artistName.trim().isNotEmpty) 'artist_name': artistName,
      },
    );
    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: {'User-Agent': userAgent})
          .timeout(const Duration(seconds: 12));
    } on Object {
      throw const LyricsException(
        'Could not reach the lyrics service. Check your connection.',
      );
    }
    if (response.statusCode != 200) {
      throw LyricsException('Lyrics service error (${response.statusCode}).');
    }
    return parseLrclibSearch(
      utf8.decode(response.bodyBytes),
      trackName: trackName,
      artistName: artistName,
      durationSeconds: durationSeconds,
    );
  }
}

/// Cleans an upload title for lyrics lookup: underscores, bracket
/// noise, "(256k)", "feat.", "Cover", trailing artist tags.
/// Audius titles are uploader text ("Tomar_Jonno_Nilche_Tara-
/// Arnob[Lyrics](128k)"); LRCLIB is keyed on clean title + artist.
String cleanLyricsTitle(String raw) {
  var title = raw.replaceAll('_', ' ');
  title = title.replaceAll(RegExp(r'\[[^\]]*\]'), ' ');
  title = title.replaceAll(
    RegExp(
      r'\((?:[^)]*(?:lyrics?|kbps|\d+k|cover|official|audio|video|remix)[^)]*)\)',
      caseSensitive: false,
    ),
    ' ',
  );
  title = title.replaceAll(
    RegExp(r'\b(?:feat\.?|ft\.?|featuring)\b.*$', caseSensitive: false),
    ' ',
  );
  title = title.replaceAll(
    RegExp(
      r'\b(?:cover|lyrics?|official audio|full song)\b',
      caseSensitive: false,
    ),
    ' ',
  );
  title = title.replaceAll(RegExp(r'\s+'), ' ').trim();
  title = title.replaceAll(RegExp(r'[\-–—|]+\s*$'), '').trim();
  return title.isEmpty ? raw.trim() : title;
}

Set<String> _words(String value) => value
    .toLowerCase()
    .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
    .split(RegExp(r'\s+'))
    .where((w) => w.length > 1)
    .toSet();

/// 0..1 similarity of an LRCLIB candidate to the wanted track.
/// Title words dominate; artist and duration break ties. A low
/// score means "different song" and must not be served.
double lrclibCandidateScore(
  Map<String, Object?> entry, {
  required String trackName,
  required String artistName,
  int? durationSeconds,
}) {
  final wantTitle = _words(cleanLyricsTitle(trackName));
  final gotTitle = _words('${entry['trackName'] ?? ''}');
  if (wantTitle.isEmpty || gotTitle.isEmpty) return 0;
  final titleHit = wantTitle.intersection(gotTitle).length / wantTitle.length;
  var score = titleHit * 0.7;
  final wantArtist = _words(artistName);
  final gotArtist = _words('${entry['artistName'] ?? ''}');
  if (wantArtist.isNotEmpty && gotArtist.isNotEmpty) {
    score +=
        wantArtist.intersection(gotArtist).length / wantArtist.length * 0.2;
  } else {
    score += 0.1;
  }
  final duration = (entry['duration'] as num?)?.toDouble();
  if (durationSeconds != null && duration != null && durationSeconds > 0) {
    final diff = (duration - durationSeconds).abs();
    score += diff <= 3 ? 0.1 : (diff <= 10 ? 0.05 : 0);
  } else {
    score += 0.05;
  }
  return score;
}

/// Parses one LRCLIB `/api/get` response object.
Lyrics? parseLrclibResponse(String body) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    throw const LyricsException('Lyrics service sent unreadable data.');
  }
  if (decoded is! Map) return null;
  return _lyricsFromLrclibEntry(decoded.cast<String, Object?>());
}

/// Parses an LRCLIB `/api/search` array. With a wanted track,
/// candidates are scored and anything below threshold is rejected
/// (wrong-song lyrics are worse than none); synced wins ties.
Lyrics? parseLrclibSearch(
  String body, {
  String trackName = '',
  String artistName = '',
  int? durationSeconds,
}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } on FormatException {
    throw const LyricsException('Lyrics service sent unreadable data.');
  }
  if (decoded is! List) return null;
  Lyrics? best;
  var bestScore = -1.0;
  for (final raw in decoded) {
    if (raw is! Map) continue;
    final entry = raw.cast<String, Object?>();
    final lyrics = _lyricsFromLrclibEntry(entry);
    if (lyrics == null) continue;
    final score = trackName.isEmpty
        ? (lyrics.hasSynced ? 1.0 : 0.5)
        : lrclibCandidateScore(
                entry,
                trackName: trackName,
                artistName: artistName,
                durationSeconds: durationSeconds,
              ) +
              (lyrics.hasSynced ? 0.05 : 0);
    if (trackName.isNotEmpty && score < 0.55) continue;
    if (score > bestScore) {
      bestScore = score;
      best = lyrics;
    }
  }
  return best;
}

Lyrics? _lyricsFromLrclibEntry(Map<String, Object?> json) {
  if (json['instrumental'] == true) {
    return const Lyrics(plain: 'Instrumental', source: 'lrclib');
  }
  final syncedText = (json['syncedLyrics'] as String? ?? '').trim();
  final plainText = (json['plainLyrics'] as String? ?? '').trim();
  if (syncedText.isEmpty && plainText.isEmpty) return null;
  if (syncedText.isNotEmpty) {
    final parsed = parseLrc(syncedText, origin: 'lrclib');
    return Lyrics(
      synced: parsed.synced,
      plain: plainText.isNotEmpty ? plainText : parsed.plain,
      source: 'lrclib',
    );
  }
  return Lyrics(plain: plainText, source: 'lrclib');
}

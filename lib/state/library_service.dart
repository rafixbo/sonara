/// Local MP3 import (copies into the app library, reads ID3 tags
/// including embedded lyrics and cover art) and lyrics resolution
/// with an on-device cache: embedded -> sidecar .lrc -> LRCLIB.
library;

import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/format.dart';
import '../core/id3.dart';
import '../core/lyrics.dart';
import '../core/models.dart';

/// Bundled original demo tracks (synthesised for Sonara, with
/// original synced lyrics). They make the player and the lyrics
/// screen work the moment the app opens, online or offline.
List<Track> demoTracks() => [
  Track(
    id: 'demo:midnight-drive',
    title: 'Midnight Drive (Demo)',
    artist: 'Sonara Demo',
    album: 'Sonara Demo Tracks',
    source: TrackSource.demo,
    uri: 'assets/demo/midnight-drive.mp3',
    artworkUrl: 'assets/demo/midnight-drive.png',
    durationMs: 58143,
    genre: 'Chill',
  ),
  Track(
    id: 'demo:monsoon-morning',
    title: 'Monsoon Morning (Demo)',
    artist: 'Sonara Demo',
    album: 'Sonara Demo Tracks',
    source: TrackSource.demo,
    uri: 'assets/demo/monsoon-morning.mp3',
    artworkUrl: 'assets/demo/monsoon-morning.png',
    durationMs: 53174,
    genre: 'Acoustic',
  ),
  Track(
    id: 'demo:focus-flow',
    title: 'Focus Flow (Demo)',
    artist: 'Sonara Demo',
    album: 'Sonara Demo Tracks',
    source: TrackSource.demo,
    uri: 'assets/demo/focus-flow.mp3',
    artworkUrl: 'assets/demo/focus-flow.png',
    durationMs: 58000,
    genre: 'Ambient',
  ),
];

class ImportOutcome {
  const ImportOutcome({required this.tracks, required this.skipped});

  final List<Track> tracks;
  final int skipped;
}

class LibraryService {
  LibraryService(this._prefs);

  final SharedPreferences _prefs;
  final LrclibClient _lrclib = LrclibClient();

  static const _lyricsCacheKey = 'sonara.lyricsCache.v1';

  /// Lets the user pick MP3 files and imports them into the app
  /// library folder so they keep playing after the picker closes.
  /// On web there is no durable file copy, so picked files are
  /// referenced by name only and the UI explains the limit.
  Future<ImportOutcome> pickAndImport() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp3'],
    );
    if (picked.isEmpty) return const ImportOutcome(tracks: [], skipped: 0);

    final tracks = <Track>[];
    var skipped = 0;
    Directory? libraryDir;
    if (!kIsWeb) {
      final docs = await getApplicationDocumentsDirectory();
      libraryDir = Directory('${docs.path}/sonara-library');
      await libraryDir.create(recursive: true);
    }

    for (final file in picked) {
      if (!isAudioFile(file.name)) {
        skipped++;
        continue;
      }
      try {
        tracks.add(await _importOne(file, libraryDir));
      } on Object catch (error) {
        debugPrint('Sonara import skipped ${file.name}: $error');
        skipped++;
      }
    }
    return ImportOutcome(tracks: tracks, skipped: skipped);
  }

  Future<Track> _importOne(PlatformFile file, Directory? libraryDir) async {
    final parsed = parseFileName(file.name);
    var title = parsed.title;
    var artist = parsed.artist;
    var album = '';
    var lyrics = '';
    int? durationMs;
    String? artworkPath;
    String storedPath;

    if (kIsWeb) {
      // Web demo: bytes cannot be persisted as files; keep metadata
      // from the name and let online/demo playback carry the demo.
      storedPath = file.name;
    } else {
      final sourcePath = file.path;
      if (sourcePath == null) {
        throw StateError('Picked file has no path');
      }
      final safeName = file.name.replaceAll(RegExp(r'[^\w.\- ]'), '_');
      final destination = File(
        '${libraryDir!.path}/${DateTime.now().millisecondsSinceEpoch}-$safeName',
      );
      await File(sourcePath).copy(destination.path);
      storedPath = destination.path;

      // Sidecar .lrc next to the original file, if the picker
      // exposed a real path beside it.
      final sidecar = File(
        sourcePath.replaceAll(RegExp(r'\.mp3$', caseSensitive: false), '.lrc'),
      );
      if (await sidecar.exists()) {
        lyrics = await sidecar.readAsString();
      }

      try {
        // Read only the header: tags live at the front of the file,
        // so import stays cheap even for large MP3s.
        final raf = await File(storedPath).open();
        try {
          final header = await raf.read(512 * 1024);
          final tag = parseId3(header);
          if (tag.title.isNotEmpty) title = tag.title;
          if (tag.artist.isNotEmpty) artist = tag.artist;
          album = tag.album;
          if (lyrics.isEmpty && tag.lyrics.isNotEmpty) {
            lyrics = tag.lyrics;
          }
          if (tag.durationMs != null && tag.durationMs! > 0) {
            durationMs = tag.durationMs;
          }
          if (tag.pictureBytes != null) {
            final artFile = File(
              '${libraryDir.path}/art-${DateTime.now().millisecondsSinceEpoch}.jpg',
            );
            await artFile.writeAsBytes(tag.pictureBytes!);
            artworkPath = artFile.path;
          }
        } finally {
          await raf.close();
        }
      } on Object catch (error) {
        debugPrint('Sonara tag read failed for ${file.name}: $error');
      }
    }

    return Track(
      id: 'local:${newId()}',
      title: title,
      artist: artist,
      album: album,
      source: TrackSource.local,
      uri: storedPath,
      artworkUrl: artworkPath,
      durationMs: durationMs,
      lyrics: lyrics,
    );
  }

  Map<String, Object?> _readCache() {
    final raw = _prefs.getString(_lyricsCacheKey);
    if (raw == null) return {};
    try {
      return (jsonDecode(raw) as Map).cast<String, Object?>();
    } on Object {
      return {};
    }
  }

  Future<void> _writeCache(Map<String, Object?> cache) =>
      _prefs.setString(_lyricsCacheKey, jsonEncode(cache));

  /// Resolves lyrics for [track]: embedded/sidecar text first, then
  /// the on-device cache, then LRCLIB (cached afterwards, including
  /// negative results for a day so we never hammer the service).
  Future<Lyrics> lyricsFor(Track track, {bool allowNetwork = true}) async {
    if (track.source == TrackSource.demo) {
      final asset = track.uri.replaceAll('.mp3', '.lrc');
      try {
        final text = await rootBundle.loadString(asset);
        return parseLrc(text, origin: 'demo');
      } on Object {
        // Fall through to embedded text below.
      }
    }
    if (track.lyrics.trim().isNotEmpty) {
      return lyricsFromText(track.lyrics, origin: 'embedded');
    }

    final cache = _readCache();
    final cached = cache[track.id];
    if (cached is Map) {
      final entry = cached.cast<String, Object?>();
      final fetchedAt = DateTime.tryParse(entry['fetchedAt'] as String? ?? '');
      // Hits keep 30 days; misses only 1 day, so a song LRCLIB
      // gains tomorrow is not hidden for a month.
      final isMiss = entry['lyrics'] == null;
      final fresh =
          fetchedAt != null &&
          DateTime.now().difference(fetchedAt) <
              Duration(days: isMiss ? 1 : 30);
      if (fresh) {
        final data = entry['lyrics'];
        if (data is Map) {
          return Lyrics.fromJson(data.cast<String, Object?>());
        }
        return const Lyrics(source: 'none');
      }
    }

    if (!allowNetwork) return const Lyrics(source: 'none');

    Lyrics? found;
    final cleanTitle = cleanLyricsTitle(track.title);
    final durationSeconds = track.durationMs != null
        ? track.durationMs! ~/ 1000
        : null;
    try {
      found = await _lrclib.fetch(
        trackName: cleanTitle,
        artistName: track.artist,
        albumName: track.album,
        durationSeconds: durationSeconds,
      );
      found ??= await _lrclib.search(
        trackName: cleanTitle,
        artistName: track.artist,
        durationSeconds: durationSeconds,
      );
      // Title-only scored fallback: uploader names rarely match
      // the real artist, but scoring rejects wrong songs.
      found ??= await _lrclib.search(
        trackName: cleanTitle,
        artistName: '',
        durationSeconds: durationSeconds,
      );
    } on LyricsException {
      rethrow;
    }

    cache[track.id] = {
      'fetchedAt': DateTime.now().toIso8601String(),
      'lyrics': found?.toJson(),
    };
    // Keep the cache bounded: oldest entries fall off.
    if (cache.length > 300) {
      final keys = cache.keys.toList();
      for (final key in keys.take(cache.length - 300)) {
        cache.remove(key);
      }
    }
    await _writeCache(cache);
    return found ?? const Lyrics(source: 'none');
  }

  /// Saves user-pasted lyrics for a track into the cache.
  Future<void> saveLyrics(Track track, Lyrics lyrics) async {
    final cache = _readCache();
    cache[track.id] = {
      'fetchedAt': DateTime.now().toIso8601String(),
      'lyrics': lyrics.toJson(),
    };
    await _writeCache(cache);
  }
}

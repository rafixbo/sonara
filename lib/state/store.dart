/// App-wide state: library, playlists, favourites, subscriptions,
/// history and settings, persisted locally with SharedPreferences.
/// No account, no cloud: everything lives on the device.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/library.dart';
import '../core/models.dart';

enum AppThemeMode { black, dark, light, system }

class AppSettings {
  AppSettings({
    this.themeMode = AppThemeMode.black,
    this.accentIndex = 0,
    this.dataSaver = false,
    this.defaultSpeed = 1.0,
    this.equalizerPreset = 'Flat',
    this.defaultCollection = 'netlabels',
    this.skipSilence = false,
  });

  AppThemeMode themeMode;

  /// Index into the accent palette in the theme.
  int accentIndex;

  /// Data saver: smaller artwork, fewer online requests.
  bool dataSaver;
  double defaultSpeed;
  String equalizerPreset;
  /// Default Internet Archive collection shown on Home.
  String defaultCollection;
  bool skipSilence;

  Map<String, Object?> toJson() => {
        'themeMode': themeMode.name,
        'accentIndex': accentIndex,
        'dataSaver': dataSaver,
        'defaultSpeed': defaultSpeed,
        'equalizerPreset': equalizerPreset,
        'defaultCollection': defaultCollection,
        'skipSilence': skipSilence,
      };

  factory AppSettings.fromJson(Map<String, Object?> json) => AppSettings(
        themeMode: AppThemeMode.values.firstWhere(
          (m) => m.name == json['themeMode'],
          orElse: () => AppThemeMode.black,
        ),
        accentIndex: (json['accentIndex'] as num?)?.toInt() ?? 0,
        dataSaver: json['dataSaver'] as bool? ?? false,
        defaultSpeed: (json['defaultSpeed'] as num?)?.toDouble() ?? 1.0,
        equalizerPreset: json['equalizerPreset'] as String? ?? 'Flat',
        defaultCollection:
            json['defaultCollection'] as String? ??
                json['radioCountry'] as String? ??
                'netlabels',
        skipSilence: json['skipSilence'] as bool? ?? false,
      );
}

class AppStore extends ChangeNotifier {
  AppStore(this._prefs);

  final SharedPreferences _prefs;

  static const _libraryKey = 'sonara.library.v1';
  static const _settingsKey = 'sonara.settings.v1';

  LibraryBackup library = LibraryBackup();
  AppSettings settings = AppSettings();
  bool loaded = false;

  static Future<AppStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final store = AppStore(prefs);
    final libraryJson = prefs.getString(_libraryKey);
    if (libraryJson != null) {
      try {
        store.library = LibraryBackup.decode(libraryJson);
      } on FormatException {
        store.library = LibraryBackup();
      }
    }
    final settingsJson = prefs.getString(_settingsKey);
    if (settingsJson != null) {
      try {
        store.settings = AppSettings.fromJson(
          (jsonDecode(settingsJson) as Map).cast<String, Object?>(),
        );
      } on Object {
        store.settings = AppSettings();
      }
    }
    store.loaded = true;
    return store;
  }

  Future<void> _saveLibrary() async {
    await _prefs.setString(_libraryKey, library.encode());
    notifyListeners();
  }

  Future<void> saveSettings() async {
    await _prefs.setString(_settingsKey, jsonEncode(settings.toJson()));
    notifyListeners();
  }

  // ---- Local library -------------------------------------------------

  Future<int> addLocalTracks(List<Track> tracks) async {
    final known = {for (final t in library.localTracks) t.uri};
    var added = 0;
    for (final track in tracks) {
      if (known.add(track.uri)) {
        library.localTracks.add(track);
        added++;
      }
    }
    if (added > 0) await _saveLibrary();
    return added;
  }

  Future<void> removeLocalTrack(String id) async {
    library.localTracks.removeWhere((t) => t.id == id);
    await _saveLibrary();
  }

  Future<void> updateTrack(Track track) async {
    final index = library.localTracks.indexWhere((t) => t.id == track.id);
    if (index >= 0) library.localTracks[index] = track;
    await _saveLibrary();
  }

  // ---- Favourites ----------------------------------------------------

  bool isFavorite(String trackId) =>
      library.favorites.any((t) => t.id == trackId);

  Future<void> toggleFavorite(Track track) async {
    if (isFavorite(track.id)) {
      library.favorites.removeWhere((t) => t.id == track.id);
    } else {
      library.favorites.insert(0, track);
    }
    await _saveLibrary();
  }

  // ---- Playlists -----------------------------------------------------

  Future<Playlist> createPlaylist(String name) async {
    final playlist = Playlist(id: newId(), name: name.trim());
    library.playlists.add(playlist);
    await _saveLibrary();
    return playlist;
  }

  Future<void> deletePlaylist(String id) async {
    library.playlists.removeWhere((p) => p.id == id);
    await _saveLibrary();
  }

  Future<void> renamePlaylist(String id, String name) async {
    for (final playlist in library.playlists) {
      if (playlist.id == id) playlist.name = name.trim();
    }
    await _saveLibrary();
  }

  /// Returns true when the track was added (false = already there).
  Future<bool> addToPlaylist(String playlistId, Track track) async {
    for (final playlist in library.playlists) {
      if (playlist.id == playlistId) {
        final added = playlist.add(track);
        if (added) await _saveLibrary();
        return added;
      }
    }
    return false;
  }

  Future<void> removeFromPlaylist(String playlistId, String trackId) async {
    for (final playlist in library.playlists) {
      if (playlist.id == playlistId) {
        playlist.tracks.removeWhere((t) => t.id == trackId);
      }
    }
    await _saveLibrary();
  }

  Future<void> moveInPlaylist(String playlistId, int from, int to) async {
    for (final playlist in library.playlists) {
      if (playlist.id == playlistId) playlist.move(from, to);
    }
    await _saveLibrary();
  }

  // ---- Subscriptions -------------------------------------------------

  bool isSubscribed(String feedUrl) =>
      library.subscriptions.any((s) => s.feedUrl == feedUrl);

  Future<void> toggleSubscription(Subscription subscription) async {
    if (isSubscribed(subscription.feedUrl)) {
      library.subscriptions
          .removeWhere((s) => s.feedUrl == subscription.feedUrl);
    } else {
      library.subscriptions.insert(0, subscription);
    }
    await _saveLibrary();
  }

  // ---- History -------------------------------------------------------

  Future<void> recordPlay(Track track) async {
    library.history = recordPlayInHistory(library.history, track);
    await _saveLibrary();
  }

  Future<void> clearHistory() async {
    library.history = [];
    await _saveLibrary();
  }

  // ---- Backup --------------------------------------------------------

  String exportBackup() => library.encode();

  Future<({int tracks, int playlists, int favorites, int subscriptions})>
      importBackup(String source) async {
    final incoming = LibraryBackup.decode(source);
    final result = mergeBackup(library, incoming);
    await _saveLibrary();
    return result;
  }
}

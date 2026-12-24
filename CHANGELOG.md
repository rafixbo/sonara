# Changelog

## 1.0.1 — 2026-12-24

Install fix for budget/older phones (reported as "App not installed"
on an itel phone).

- APKs are now signed with v1 + v2 + v3 signature schemes instead of
  v2 only, so older installers accept them.
- Split-per-ABI APKs are published beside the universal APK:
  `armeabi-v7a` (32-bit phones), `arm64-v8a` (most modern phones) and
  `x86_64` (emulators/ChromeOS). The split APKs are much smaller than
  the universal build, which helps low-storage phones.
- Minimum Android version is unchanged: Android 7.0 (API 24) or newer,
  which is the floor of the current Flutter engine.

## 1.0.0 — 2026-12-24

First public release.

- Online MP3 playback from legal keyless sources: Audius trending,
  genre shelves and search; Internet Archive collection browse,
  search and MP3 expansion. Only playable Audius streams are listed.
- Synced lyrics first-class: LRCLIB lookup with on-device cache,
  embedded ID3 lyrics, sidecar `.lrc`, paste-your-own, tap-to-seek
  line highlighting.
- Local MP3 library: import with ID3 metadata and cover art, albums,
  artists, sorting, search.
- Playlists, favourites, history, continue listening, play queue
  with shuffle/repeat/play-next/reorder, mini-player + full player.
- Background playback with media notification controls (Android).
- Dark-black AMOLED flagship theme, dark/light/system options, six
  accents, smooth Material 3 motion everywhere.
- Equalizer presets (Android), speed control, skip silence, sleep
  timer, data saver, library backup export/import.
- Three original demo tracks with original synced lyrics.
- No account, no video, no YouTube fetching, no trackers.

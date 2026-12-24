# Changelog

## 1.1.0 — 2026-12-24

Online playback reliability fix plus a full UI redesign, after
real-device reports that many songs did not play and every screen
looked bad.

Playback:

- Root cause found with live measurements: Audius search results
  embed a signed creator-node stream URL, and those nodes go dead.
  In a 39-track trending sample only 33 signed URLs streamed
  (503 / connection closed / 404 — including the reported
  "Adho Raat" cover), while the official Audius stream endpoint
  streamed 39/39. Sonara now always plays through the fresh
  stream endpoint, which also repairs favourites/history saved
  with dead signed URLs.
- Stream failures are no longer silent: the player retries once
  with a freshly resolved URL, then skips to the next playable
  track with a visible message. A 30-second load watchdog covers
  streams that neither play nor error.
- Internet Archive now prefers a mobile-friendly MP3 derivative
  (128 kbps / VBR) over the largest file, so songs start faster
  on mobile data. Archive sampled 50/50 playable.
- Search tries spelling variants (Bengali transliteration and
  shorter phrases): "Adho Raat a jodi ghum" now finds "Adho Raat",
  "Tumar Jonno Nilche Tara" finds the Arnob upload. Catalogue
  titles are cleaned of upload noise. When a song is genuinely
  not in the legal catalogue, search says so plainly and suggests
  searches that do play.
- Playback requests carry an honest Sonara User-Agent.

UI (Material 3 + Fluent-style glass, dark black):

- New design system: Plus Jakarta Sans typography, neutral
  surfaces with hairline borders, glass mini-player / floating
  navigation pill / sheets / cards over a solid true-black base.
  Backdrop blur is limited to small docked surfaces so scrolling
  stays smooth and battery stays low on budget phones.
- Home hero card, artwork-forward shelves with glass play pills,
  animated equalizer on the playing row, pill search with
  suggestions, glass player tool bar, artwork swipe for
  next/previous, white active lyric line with fade mask.
- Tabs keep their state and scroll position and cross-fade fast;
  list entrances no longer replay while scrolling.
- Real screenshots from the running build in docs/screenshots.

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

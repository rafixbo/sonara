# Changelog

## 1.2.0 — 2026-12-24

Deep audit after real-device reports that songs still did not play
reliably. Measured live: 65/65 sampled Audius/Archive streams are
playable, but Audius median time-to-first-byte is ~3.6s at
320 kbps and Archive ~2.9s, so on mobile data slow starts and
rebuffers looked like broken songs, and several paths stalled
silently.

Playback:
- Faster first sound: Android load control starts after ~0.8s
  buffered (was ~2.5s default) with a deep max buffer for dips.
- Online audio is cached on device (lock-caching source), so
  replays, retries and seek-backs do not re-download.
- Stall watchdog on every transition (skip/jump/seek/resume) and
  mid-track, 18s, respecting pause intent — playback the user
  paused never restarts itself; recovery wraps the queue, keeps
  position on retry, and never drops a failure silently.
- Rapid-tap generation guard, seek-on-release (no seek storm),
  clamped seeks, guarded player calls with visible errors.
- Audius discovery-host fallback; gated tracks filtered;
  Archive clock-string durations parse; huge items capped.
- Background: foreground service survives pause (Transsion/itel
  killers), notification no longer forced ongoing.

Lyrics:
- Genre is no longer sent as album (it poisoned exact matching);
  upload titles are cleaned, LRCLIB candidates are scored by
  title/artist/duration and wrong songs are rejected, title-only
  scored fallback added, miss cache shortened to 1 day.
- Honest limit: measured synced-lyrics hit rate on the listed
  catalogue was 1/56 before this fix; LRCLIB simply lacks most
  Audius/Bengali-upload tracks. Paste-your-own still works.

UI/perf:
- Player fits 360x640 screens; mini-player Lyrics button opens
  lyrics; backdrop blur removed from scrolling surfaces (the
  main scroll-jank source on budget GPUs); albums grid overflow
  fixed; search clear/race bugs fixed; data saver now really
  reduces trending rows and small-tile artwork; corrupt library
  data can no longer black-screen startup; hidden tabs pause
  tickers and leave the semantics tree.

Note on YouTube JSON: unofficial InnerTube/JSON endpoints and
stream extraction are not legal/ToS-compliant and are not used.
The only legal YouTube routes (Data API metadata with a key, and
official embed video playback) conflict with the no-video,
background-audio scope, so Sonara stays on legal catalogues.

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

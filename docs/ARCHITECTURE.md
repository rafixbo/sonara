# Sonara architecture

## Stack choice

Flutter 3.47 / Dart 3.13, one codebase for the Android APK (the
flagship) and the GitHub Pages web demo. Flutter was chosen because
the product is motion-led: Material 3 widgets, hero shared-element
transitions, spring sheets and animated navigation are first-class,
and `just_audio` + `audio_service` provide hardware-decoded playback
with a real Android media session and notification controls without
hand-rolled platform code. Native Kotlin/Compose would also serve the
Android vibe, but would need a second web codebase for the demo and
slower iteration across both.

## Modules

```
lib/
  core/     pure, unit-tested logic, no plugin types
    models.dart    Track / Playlist / Subscription / HistoryEntry
    queue.dart     QueueState: shuffle, repeat, navigation, reorder
    library.dart   sort, group, search, portable JSON backup + merge
    lyrics.dart    LRC parser, active-line search, LRCLIB client/parsers
    online.dart    Internet Archive + Audius clients and parsers
    format.dart    duration/count/bytes/date/HTML/filename helpers
  state/
    store.dart           persisted library, playlists, favourites,
                         history, subscriptions, settings
    player.dart          PlayerController + audio_service handler,
                         equalizer presets, sleep timer, speed
    library_service.dart MP3 import + ID3 tags, demo tracks,
                         lyrics resolution and cache
  ui/       screens and widgets (home, search, library, player,
            mini-player, lyrics, settings, track lists, actions)
  main.dart edge-to-edge setup, audio service init with in-app
            fallback, shell with animated navigation + mini-player
```

## Playback

`PlayerController` owns one `just_audio` player and an immutable
`QueueState`. Queue operations return new snapshots, which keeps UI
rebuilds predictable and the logic fully unit-testable. Sources are
asset (demo), file (local) or URI (online). On Android the player
runs through an `AndroidEqualizer` pipeline; presets are 5-point
curves interpolated onto the device band count. Speed is clamped to
0.5x-3.0x, skip-silence is guarded, and the sleep timer is a single
`Timer` — there is no polling anywhere.

`SonaraAudioHandler` (audio_service) broadcasts playback state,
controls, queue and media item, and handles system play/pause/skip/
seek. If audio-service initialisation fails (some web/desktop cases),
playback continues in-app and the failure is logged, never fatal.

## Online sources

Both sources are plain HTTPS JSON with a descriptive User-Agent, a
20-second timeout, and user-readable `OnlineException` failures that
never block local playback.

- **Audius** (`discoveryprovider.audius.co`, `app_name=Sonara`, no
  secret): trending, genre shelves, search. Only tracks carrying a
  signed `stream.url` are listed — catalogue entries without one
  answer 403 on the stream endpoint (verified live 2026-12-24), so
  listing them would ship dead taps.
- **Internet Archive** (advancedsearch + metadata): collection browse
  sorted by downloads, search, item expansion. MP3 files only,
  samples/previews filtered when full tracks exist, one file per base
  name keeping the largest, direct `archive.org/download/...` URLs.

## Lyrics resolution

Order: demo `.lrc` asset, embedded ID3 / sidecar text on the track,
on-device cache (30-day freshness, capped at 300 entries, negative
results cached too), then LRCLIB exact lookup and search fallback.
Pasted lyrics are saved into the same cache. The synced view binary-
searches the active line from the position stream, glides it to
centre, pauses auto-scroll while the user scrolls, and seeks on tap.

## Persistence and privacy

Library, playlists, favourites, history, subscriptions and settings
persist in SharedPreferences as versioned JSON; the same shape is the
portable backup format. Imported MP3s are copied into the app
documents library folder with extracted cover art beside them. There
is no account, no backend, no analytics and no tracker; network calls
go only to Audius, Internet Archive and LRCLIB (plus artwork hosts
those APIs return).

## Battery discipline

True-black default theme, hardware audio decoding, foreground service
only while playing (`androidStopForegroundOnPause`), no background
polling or sync, debounced search, cached lyrics/metadata/artwork,
data-saver toggle, cheap solid-colour ambient glow, lazy lists with
stable keys and capped image cache widths. No measured drain claim is
made; these are design choices, proven on real devices.

## Failure states

Every online shelf loads independently with skeleton, empty and error
states plus retry; a dead source never blanks the app. Lyrics have
loading, no-match (with paste-your-own), plain and synced states.
Web local import explains its persistence limit in place. The
equalizer reports unsupported platforms instead of pretending.

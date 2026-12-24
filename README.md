<p align="center">
  <img src="assets/brand/banner.png" alt="Sonara — online MP3 player with beautiful synced lyrics" width="100%">
</p>

<p align="center">
  <a href="https://rafixbo.github.io/sonara/"><img alt="Live demo" src="https://img.shields.io/badge/demo-live-8B6CFF?style=flat-square"></a>
  <a href="https://github.com/rafixbo/sonara/releases"><img alt="Release" src="https://img.shields.io/github/v/release/rafixbo/sonara?style=flat-square&color=FF6B6B"></a>
  <img alt="Tests" src="https://img.shields.io/badge/tests-76%20passing-34D399?style=flat-square">
  <img alt="License" src="https://img.shields.io/badge/license-MIT-blue?style=flat-square">
  <img alt="Platform" src="https://img.shields.io/badge/platform-Android%20%2B%20Web-black?style=flat-square">
</p>

# Sonara

**An online MP3 player with beautiful synced lyrics.** Dark-black AMOLED,
smooth Android motion in every transition, legal online music with no
account, your local MP3 library beside it, and the lowest practical
battery drain. Audio only — no video, ever.

<p align="center">
  <img src="docs/screenshots/home.png" alt="Sonara home" width="180">
  <img src="docs/screenshots/search.png" alt="Sonara search" width="180">
  <img src="docs/screenshots/player.png" alt="Sonara player" width="180">
  <img src="docs/screenshots/lyrics.png" alt="Sonara synced lyrics" width="180">
</p>

> Real screenshots captured from the running v1.1.0 web build at a
> phone viewport (online shelves need internet; demo tracks shown).
> Try the real thing: **[live web demo](https://rafixbo.github.io/sonara/)**
> or the **[Android APK](https://github.com/rafixbo/sonara/releases)**.

## Why Sonara

Streaming is a rental: prices rise, catalogues shrink, offline mode is a
cache the server controls. Local-only players are excellent offline but
have no discovery. YouTube-frontend players have the beloved UX shape —
subscriptions without an account, feed, queue, background play, synced
lyrics — but depend on extracting another platform's audio.

Sonara takes that UX shape and points it at **legal online MP3 sources**
that work with no account and no API key, plus your own MP3 files.
Full evidence, competitor matrix and source verification:
[docs/RESEARCH.md](docs/RESEARCH.md).

## Features

| | |
|---|---|
| **Online MP3, live** | Audius trending/search (artists' own uploads) and Internet Archive audio collections (netlabels, music, open-source audio, 78 RPM, LibriVox) with direct MP3 streams. Verified live, keyless. |
| **Synced lyrics first** | Line-by-line LRC highlighting that glides to centre, tap a line to seek. Sources: LRCLIB lookup, embedded ID3 lyrics, sidecar `.lrc`, paste-your-own. Cached on device for 30 days. |
| **Local MP3 library** | Import MP3s into the app library, ID3 title/artist/album/lyrics/cover extraction, sidecar lyrics, albums, artists, sorting, search. |
| **NewPipe-like flow** | Home shelves, continue listening, favourites, history, playlists, play queue with reorder/swipe, play-next, shuffle, repeat, mini-player + full player. |
| **Background playback** | Media notification with controls, lock-screen metadata, queue and seek from the system media session (Android). |
| **Dark black flagship** | True `#000000` AMOLED base, Material 3 with Fluent-style glass surfaces (mini-player, floating nav, sheets), Plus Jakarta Sans typography, six accent colours, ambient player glow. |
| **Smooth Android motion** | Material 3, edge-to-edge, hero artwork morph mini-player to full player, animated navigation, list entrances, spring sheets, play/pause morph, skeleton loading, haptics. See [docs/DESIGN.md](docs/DESIGN.md). |
| **Lowest battery drain** | True-black UI, hardware audio decoding, no background polling or sync loops, debounced search, cached metadata/artwork/lyrics, data-saver toggle, no analytics or trackers. |
| **Sound tools** | Equalizer presets (Android system equalizer), playback speed, skip silence, sleep timer. |
| **Your data, portable** | Library backup export/import as one JSON file (playlists, favourites, history, local track list), merge without duplicates. |
| **Original demo tracks** | Three original synthesized songs with original synced lyrics, clearly labelled Demo, so lyrics work offline on first launch. |
| **No account, no video** | Nothing to sign up for. No YouTube fetching, no video screens, no ads, no trackers. |

## Online sources — what is live

| Source | Status in v1.0.0 | Notes |
|---|---|---|
| Audius | **Live** | Trending, genre shelves, search. Playback re-resolves through the official stream endpoint at play time (signed node URLs go dead — measured 33/39 vs 39/39, 2026-12-24). |
| Internet Archive | **Live** | Collection browse + search, item expansion to MP3 files, sample/preview filtering, mobile-friendly derivative choice (128 kbps/VBR first). |
| LRCLIB | **Live** | Synced lyrics lookup + search fallback, cached locally, graceful no-match state. |
| Local MP3 | **Live** | Import, tags, embedded/sidecar lyrics. |
| Radio (radio-browser) | Roadmap | Verified keyless, cut from v1 to keep MP3-plus-lyrics scope tight. |
| Jamendo / ccMixter / FMA | Cut / roadmap | Key-gated, hotlink or shutdown issues — see RESEARCH.md verdicts. |

Catalogue honesty: legal catalogues are not Spotify/YouTube catalogues.
Audius and Internet Archive content and metadata quality vary, and
lyrics coverage depends on LRCLIB/embedded matches (Bangla coverage may
be limited). Sonara says so in-app instead of pretending.

## Battery design

- True-black `#000000` UI: AMOLED pixels are off.
- Hardware-decoded audio; the foreground playback service runs only
  while music plays and stops on pause.
- No background polling, sync loops, analytics or trackers.
- Search is debounced; lyrics, metadata and artwork are cached, so
  repeat plays are local.
- Data-saver setting reduces artwork size and online requests.
- Ambient player glow is a static radial gradient; glass backdrop
  blur is limited to small docked surfaces, never full-screen or
  scrolling areas.

No measured drain numbers are claimed — design choices are stated
honestly and real-device testing is the proof.

## Quick start

### Android

Download the APK from
[Releases](https://github.com/rafixbo/sonara/releases) and install it
(sideload). The release APKs are debug-signed; see release notes.
Requires Android 7.0 (API 24) or newer.

Which APK should you pick?

- `sonara-v1.1.0-armeabi-v7a.apk` — 32-bit phones, including most
  budget/itel/Tecno/Infinix models. Smallest download.
- `sonara-v1.1.0-arm64-v8a.apk` — most modern 64-bit phones.
- `sonara-v1.1.0-x86_64.apk` — emulators and ChromeOS.
- `sonara-v1.1.0-universal.apk` — every architecture in one file, if
  you are not sure. It is the largest download.

If a split APK says "App not installed", try the universal APK; if
that also fails, check that the phone runs Android 7.0 or newer and
has free storage for the install.

### Web demo

Open https://rafixbo.github.io/sonara/ — online and demo playback work
in the browser. Local MP3 import on web cannot persist files like
Android; the app explains this in place.

### Build from source

```sh
git clone https://github.com/rafixbo/sonara.git
cd sonara
flutter pub get
flutter test
flutter run            # connected Android device
flutter build apk --release
flutter build web --release --base-href /sonara/
```

Requires Flutter 3.47+ / Dart 3.13+ and, for Android, JDK 17.

## Architecture

Flutter (one codebase for Android APK + web demo), Material 3 motion,
`just_audio` + `audio_service` for playback and the media session.
Pure, unit-tested core modules for queue, library, lyrics (LRC) and
online-source parsing; state in a small persisted store; no backend,
no account, no embedded keys.

Details: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) ·
[docs/DESIGN.md](docs/DESIGN.md) ·
[docs/RESEARCH.md](docs/RESEARCH.md)

## Roadmap

- Legal MP3 radio (radio-browser) as a complement shelf.
- Followed collections/artists feed refinements.
- Download/cache where source licence and terms clearly allow it.
- Word-by-word synced lyrics where LRCLIB provides them.
- More legal keyless catalogues as they verify.

## FAQ

**Is this a YouTube player?** No. Unofficial YouTube JSON/InnerTube
endpoints and stream extraction are not legal/ToS-compliant, so
Sonara does not use them; official embed playback is video-only
and conflicts with background audio. No YouTube fetching, extraction or
embedding, and no video anywhere. Online music is Audius + Internet
Archive only.

**Do I need an account or API key?** No. Both sources and LRCLIB work
keyless; nothing secret is embedded in the app.

**Why is a track missing lyrics?** LRCLIB has no match and the file has
no embedded/sidecar lyrics. Paste lyrics once and Sonara keeps them on
device.

**Why does the equalizer not work on web?** It uses the Android system
equalizer. Other platforms say so honestly instead of faking it.

**Does it drain battery?** It is designed not to: true-black UI,
hardware decoding, no polling/trackers, aggressive caching. See
Battery design above; no invented measurements.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Security reports:
[SECURITY.md](SECURITY.md). Changes: [CHANGELOG.md](CHANGELOG.md).

## Licence

MIT — see [LICENSE](LICENSE). Demo tracks and brand assets are original
to this project. Online catalogue content belongs to its respective
artists and archives under their own licences.

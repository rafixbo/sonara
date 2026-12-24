# Sonara — Research

**One-sentence logic:** Sonara is an **online MP3 player with beautiful synced lyrics** — a NewPipe-like experience
(subscriptions/feed, search, playlists, queue, background playback, mini + full player, history, favourites, no
account) translated to **legal online MP3 sources**, complemented by the user's local MP3 library, in a dark black
AMOLED UI with smooth Android transitions and the lowest practical battery drain.

> **Scope lock (Rafi, 2026-12-24, final):** online MP3 playback is mandatory and must be real. Audio only.
> **No video. No YouTube fetching/extraction of any kind.** Local MP3 library complements the online side.
> Dark black AMOLED, smooth Android transitions, UI priority, lowest battery drain, NewPipe-like polish.
> Existing repos are for inspiration only — original code, design and assets; no copied branding, code or extractors.

**v1 build plan (from the verification in Section 3):** Internet Archive audio + Audius (both verified live,
keyless) + LRCLIB synced lyrics + local MP3 import + original synthesized demo tracks. Legal MP3 radio streams
(radio-browser) were verified but cut from v1 to keep the MP3-plus-lyrics scope tight; they are roadmap. Jamendo, ccMixter and Free Music Archive are cut/roadmap — see verdicts.

| Source | Key needed? | Real MP3 stream? | Verdict |
|---|---|---|---|
| Internet Archive audio | No | Yes — direct `archive.org/download/{id}/{file}.mp3` | **Live in v1** |
| Audius | No — self-chosen `app_name` only | Yes — `/v1/tracks/{id}/stream`, signed `stream.url` | **Live in v1** (filter gated tracks) |
| radio-browser MP3 radio | No | Yes — station `url_resolved` | **Roadmap** (verified, cut from v1 for scope) |
| LRCLIB (lyrics) | No | n/a — `syncedLyrics` LRC text | **Live in v1** |
| Jamendo | Yes — registered `client_id`, must not be disclosed | Yes, but key-gated | **Cut from v1 / roadmap** |
| ccMixter | No | Yes — `download_url`, hotlink reliability disputed | **Roadmap** |
| Free Music Archive | API shut down | Hotlinking prohibited | **Cut** |

## 1. Problem evidence

### 1.1 Streaming is a rental, and the rent keeps rising

- Spotify's US Individual price rose again in January 2026 to $12.99/month (Student $6.99, Duo $18.99, Family
  $21.99), after earlier rises in 2023 and 2024 — "the price has now risen twice in three years"
  (https://scoredapps.com/apps/spotify-music-and-podcasts/ and https://www.techupsider.com/reviews/spotify).
- Offline listening on Spotify is Premium-only, capped (10,000 tracks per device, five devices), encrypted inside
  the app, and stops working if the device does not go online at least once every 30 days or the subscription lapses
  (https://droidgetly.com/spotify-free-vs-premium-on-android/).
- Catalogues shrink under the listener: reporting cited in 2026 reviews says Spotify removed more than 75 million
  spam/AI tracks in a year, and ordinary licensing removals are routine (https://checkthat.ai/brands/spotify/reviews,
  https://livingmethod.com/self-hosted-music-streaming-kima/).
- The local-first argument, stated plainly: a streaming offline mode is a cache the server controls; a local-first
  player treats files on the device as the primary copy, so "whatever still plays tomorrow, with no connection and
  nobody's permission, is the part of your library you actually have"
  (https://getdigr.app/blog/what-local-first-means-for-a-music-player/).
- Hacker News discussion of building one's own player shows the same frustration: people still keep folder-organised
  local libraries, miss Winamp/foobar2000-era simplicity, and call modern music software "enshittification" — a
  software business joined to a content-licensing business (https://news.ycombinator.com/item?id=44062227).
- Self-hosting threads show demand for owning the stack (Navidrome + Feishin/Symfonium are the recurring answer),
  but that requires running a server — too much for most phone-only listeners
  (https://news.ycombinator.com/item?id=45645510).

### 1.2 The gap Sonara fills

Existing options split into three camps, none of which is "online MP3 + synced lyrics, legal, no account, light":

1. **Local-only players** (Retro, Auxio, Gramophone, Musicolet, Oto): excellent offline, but no online discovery at
  all. Retro's own README says it "doesn't support music downloading or online music streaming"
  (https://github.com/RetroMusicPlayer/RetroMusicPlayer); Gramophone is "completely offline"
  (https://f-droid.org/packages/org.akanework.gramophone/).
2. **YouTube-frontend players** (NewPipe, LibreTube, InnerTune, OuterTune, OpenTune, ViMusic/RiMusic, Musify,
  YMusic): the beloved UX shape — subscriptions without an account, feed, queue, background play, synced lyrics —
  but built on fetching YouTube/YouTube Music, which is out of scope here for ToS/copyright reasons (Section 9).
3. **Subscription streaming** (Spotify etc.): full catalogue, but paid, account-bound, data-hungry, and revocable.

Sonara's bet: keep camp 2's UX and lyrics presentation, camp 1's ownership/offline strength, and fill the online
side only with sources that are legal and keyless (Section 3). Honest limit, stated up front: **legal catalogues
are not Spotify/YouTube catalogues** (Section 9). The product wins on polish, lyrics, battery and ownership — not
on pretending to have every song.

## 2. Existing players studied — feature/UX matrix

Star counts/licences for NewPipe, LibreTube, InnerTune, ViMusic, Retro, Auxio, Gramophone and VLC were read from
the GitHub API (`gh api repos/<owner>/<repo>`) on 2026-12-24 in the first research pass. OuterTune, OpenTune,
Musify and RiMusic figures below come from the cited web sources read 2026-12-24 and are dated as such. Where a
figure could not be verified it is marked **unverifiable** and not claimed. Inspiration only: Sonara copies no
code, design or assets from any of these, and respects each licence (almost all are GPL-3.0, which is another
reason to write original code rather than lift theirs).

### 2.1 Identity, scale, status

| Name | Link | Stars | Licence | Status / notes |
|---|---|---|---|---|
| NewPipe | https://github.com/TeamNewPipe/NewPipe | 41,596 | GPL-3.0 | Active; YouTube + SoundCloud/PeerTube/Bandcamp; not on Google Play |
| LibreTube | https://github.com/libre-tube/LibreTube | 13,229 | GPL-3.0 | Active; Kotlin/Material 3; Piped-instance based |
| InnerTune | https://github.com/z-huang/InnerTune | 6,172 | GPL-3.0 | Slowing; last push 2025-11-13 per GitHub API |
| OuterTune ("outerplayer") | https://github.com/outertune/outertune | 5,491 (org page, read 2026-12-24) | GPL-3.0 | **No longer in active development** per its README; InnerTune fork; local + YouTube Music |
| OpenTune / OpenPlayer-type | https://github.com/justshivv/Opentune | 1,613 as of 2026-12-23 (https://bestgithubrepositories.com/justshivv/Opentune) | GPL-3.0 | Very new (created 2026-09-17 per https://gh-trending.bintini.com/repo/justshivv/Opentune); YouTube Music via internal API; many forks already |
| ViMusic | https://github.com/vfsfitvnm/ViMusic | 9,464 | GPL-3.0 | **Archived**; last push 2024-07-15 |
| RiMusic | https://github.com/fast4x/RiMusic | unverifiable in this pass | GPL-3.0 (per https://rimusic.app) | Project closed; original repo archived July 2025 per rimusic.app |
| Musify | https://github.com/gokadzev/Musify | 4,606 as of 2026-12-23 (https://bestgithubrepositories.com/gokadzev/Musify) | GPL-3.0 | Active; Flutter; F-Droid build exists |
| YMusic | https://ymusic.click/ymusic-features/ (third-party feature summary) | n/a — closed source, no official repo found | Proprietary | Multiple unrelated Play-store apps share the name; treat all YMusic claims cautiously |
| Retro Music Player | https://github.com/RetroMusicPlayer/RetroMusicPlayer | 5,451 | GPL-3.0 | Active; local only |
| Auxio | https://github.com/OxygenCobalt/Auxio | 4,622 | GPL-3.0 | Active; local only; F-Droid only, never Play Store |
| Gramophone | https://github.com/FoedusProgramme/Gramophone | 2,457 | GPL-3.0-or-later | Active; completely offline; ~11 MiB APK on F-Droid |
| Oto Music | https://play.google.com/store/apps/details?id=com.piyush.music&hl=en_US | n/a (closed; no official repo found) | Proprietary | Some themes/EQ behind Oto+ paywall |
| Musicolet | via https://www.itechguides.com/the-best-music-player-apps-for-android-in-2026/ | n/a (closed) | Proprietary | Free, ad-free, **no Internet permission at all** |
| Poweramp | via https://soundmavericks.com/best-android-music-players/ | n/a (closed) | Proprietary, paid unlock after 15-day trial | Deepest DSP/EQ |
| AIMP | via https://www.itechguides.com/6-best-mp3-player-apps-for-android/ | n/a (closed) | Proprietary, free | Internet radio + network folders |
| VLC | https://github.com/videolan/vlc | 20,928 (GitHub mirror) | GPL-2.0 | Plays virtually anything |

### 2.2 Feature / UX matrix

| App | Navigation / home | Player + mini-player | Lyrics presentation | Queue / playlists / subscriptions | Transitions, battery, performance choices | Loved / complained (verifiable signals only) |
|---|---|---|---|---|---|---|
| **NewPipe** | Bottom tabs (home/subscriptions/playlists/history), search-first, channel pages | Background audio-only stream, popup player, enqueue from anywhere | None (video-first) | Subscribe with **no account**, subscription feed + groups, local playlists, watch/search history, export/import | Lightweight, no Google services; audio-only stream saves data/battery vs video | Loved: no account, background play. Complaints: breakage when YouTube changes, beta label, no Play Store |
| **LibreTube** | Material 3, home/trending/subscriptions/library, channel groups | Background playback, mini-player, SponsorBlock | Captions, not synced lyrics | Subscriptions + groups, user playlists + playlist bookmarks, history; optional Piped account for sync | UX polish is its stated difference from NewPipe (https://github.com/libre-tube/LibreTube); depends on Piped instances | Loved: modern UI. Complaints: instance downtime/region limits (inherent to Piped model) |
| **InnerTune** | Material 3 music-first: home shelves, search songs/albums/artists/playlists, library | Mini-player expands to full player, queue sheet, background play | Synced lyrics view in player | Local library/playlists, liked songs, history; optional account sync | Compose; needs VPN where YouTube Music unsupported | Loved: clean Material 3 music UI. Complaints: slowing maintenance (last push 2025-11-13) |
| **OuterTune** | InnerTune layout "new take on UI design", integrated local + online library | Multiple queues, Android Auto, background play, offline downloads | Lyrics (InnerTune lineage) | Advanced account sync, local + online in one library, multiple queues | Custom tag extractor instead of MediaStore's (per https://unclouded.app/apps/outertune); Android 8+ | Loved: local+streaming in one app. Complaint: **development stopped** — README itself redirects users to successors/Gramophone |
| **OpenTune** | Home built from listening, shelves, search; phone/TV/desktop/web builds | Six player layouts, true-black AMOLED player background (v1.0.3 notes, https://github.com/justshivv/Opentune/releases), background play | **Central feature:** line- and word-synced lyrics from LRCLIB and others (https://alternativeto.net/software/opentune-1/about/) | Playlists, likes, Spotify playlist import, optional sign-in sync, radio + podcasts | 15-band EQ, crossfade, loudness leveling; feature sprawl risk; very young codebase | Loved: lyrics + AMOLED + no account. Complaints unverifiable beyond youth/fork churn in this pass |
| **ViMusic / RiMusic** | Minimal Compose (ViMusic); RiMusic adds mood/genre/news shelves, favourite-artist new albums | Minimized-player optimizations, background play with stop-on-swipe option, visualizer (mic permission, off by default) | **Fetch/display/edit/translate synced or plain lyrics**, LRCLIB + KuGou providers | Playlists import/export/share, listening statistics, auto-cache with custom size | PureBlack theme among Light/Dark/Dynamic/ModernBack; audio normalization, skip-silence, speed/pitch | Loved: PureBlack + lyrics editing + stats. Complaint: both effectively ended (ViMusic archived, RiMusic closed) — extractor treadmill |
| **Musify** | Material UI, dynamic colours, search with suggestions, radio stations | Background play, built-in EQ presets, SponsorBlock | Lyrics shown in player | Custom playlists (incl. by link), Spotify playlist import, import/export data, listening recaps, optional LAN sync | Flutter, lightweight positioning; 21 languages; built-in updater | Loved: no ads/account, F-Droid. Complaint: YouTube dependency — tracks vanish when removed upstream |
| **YMusic** | Search/trending-first, local folders | Background/screen-off audio, floating popup player, mini-player, 10-band EQ | Not a headline feature in sources read | Playlists, queue, history, offline downloads | Audio-only mode marketed as data/battery saving; sleep timer | Loved: background + popup. Complaints: closed source, name collisions with clone apps, source legality opaque |
| **Retro Music** | Library tabs (songs/albums/artists/playlists/folders), smart playlists | 10+ now-playing themes (17 per one listing), gapless, drag-sort queue | Lyrics support, synced from own files | Smart playlists (recent/most played/history), folder play, tag editor | Material You; feature sprawl is the cost | Loved: themes + completeness. Complaint: explicitly no online streaming |
| **Auxio** | "Simple, rational" fast library UI | Fast, minimal player; ReplayGain via ExoPlayer | **Deliberately none** (https://github.com/OxygenCobalt/Auxio/wiki/Why-Are-These-Features-Missing%3F) | Playlists, no folder view by design | Speed/restraint as a feature; small, honest format support | Loved: speed, no bloat. Complaints are its deliberate omissions: no lyrics/EQ/sleep timer/tag editor |
| **Gramophone** | Strict Material 3, MediaStore library | Dynamic colour from artwork, ReplayGain 2.0 | **First-class .lrc lyrics** | Library/playlists, hides <60 s songs by default | Media3, small APK (~11 MiB); relies on system codecs | Loved: polish + .lrc. Complaint: completely offline; some formats silently fail per device |
| **Oto / Musicolet / Poweramp / AIMP** | Library/folder-first | Gapless/crossfade (Oto), multiple simultaneous queues (Musicolet), deepest EQ/DSP (Poweramp), radio + network folders (AIMP) | Synced lyrics (Oto, Musicolet) | Playlist import/export, per-output EQ (Musicolet) | Musicolet: no Internet permission = trust signal; Poweramp: complexity cost | Loved: offline depth. Complaints: closed source; paywalls (Oto+, Poweramp unlock); no online discovery (except AIMP radio) |

### 2.3 What Sonara takes from which repo (ideas only, original implementation)

- **NewPipe:** subscribe/follow with no account, subscription feed + groups, enqueue-from-anywhere, background
  audio, history, export/import of subscriptions/playlists/history as a file, lightweight no-Google-services
  posture. Translated: follow an Audius artist, an Internet Archive collection/creator, or a radio station; the
  feed shows their new tracks/stations.
- **LibreTube:** Material 3 polish bar, playlist bookmarks, subscription groups, search filters.
- **InnerTune / OuterTune:** music-first home shelves, mini-player → full-player expansion, queue sheet,
  album/artist-style detail pages, **local + online in one library** (OuterTune's best idea), multiple queues,
  custom metadata handling instead of trusting broken tags.
- **OpenTune:** lyrics as a headline feature, true-black AMOLED player background, player-layout care,
  LRCLIB as lyrics source (independently verified in Section 4).
- **ViMusic / RiMusic:** PureBlack theme, synced-lyrics presentation with edit/offset affordances, listening
  statistics, minimized-player optimisation, stop-on-swipe option, normalization/skip-silence as settings.
- **Musify:** search suggestions, import/export data, listening recaps, EQ presets, radio inside a music app,
  dynamic colour — and proof a Flutter music app can feel right.
- **YMusic:** background/screen-off reliability expectations, sleep timer, queue/history basics. (Not its popup
  video player — Sonara is audio-only.)
- **Retro / Oto:** now-playing design care, smart playlists (recently/most played), sleep timer, drag-reorder
  queue, folder browsing.
- **Auxio / Gramophone:** speed and restraint, fast library scan, small APK, dynamic colour from artwork,
  .lrc handling, honest format support, no useless features.
- **Musicolet:** multiple queues, minimal-permissions trust signal.
- **Poweramp / AIMP:** equalizer presets and speed/pitch are table stakes; AIMP proves internet radio belongs
  inside a music player.
- **VLC:** when a stream/format is odd, fail gracefully and say why instead of spinning forever.

### 2.4 What Sonara deliberately does NOT take, and why

- **No YouTube / YouTube Music fetching, extraction, downloading, caching or background-play workarounds**
  (NewPipe/LibreTube/InnerTune/OuterTune/OpenTune/ViMusic/RiMusic/Musify/YMusic's core mechanism): YouTube's
  Terms and API Developer Policies prohibit downloading/extracting/separating audio from video, caching copies,
  and hidden/background playback for API clients without prior written approval; the recordings are licensed to
  YouTube, not to Sonara; extractor players break whenever YouTube changes (the archived/closed state of
  ViMusic, RiMusic and OuterTune is the maintenance treadmill made visible); and Google Play policy bars apps
  that download YouTube content, which is why those apps live on F-Droid/GitHub. Sonara keeps every distribution
  door open. Sources: https://wbcomdesigns.com/youtube-to-mp3-convertors/,
  https://github.com/kevinmthau/listen-later,
  https://github.com/brittain9/speech-kit-obsidian-plugin/blob/HEAD/docs/research/youtube-transcription-acquisition.md
- **No video at all** — no popup/PiP video player (NewPipe/YMusic), no video shelves. Audio only, per scope lock.
- **No account, no cloud sync, no Piped-style instance dependency** (LibreTube/OpenTune optional sync): follows,
  history, favourites and playlists live on-device and export to a file.
- **No SponsorBlock / comments / social features:** they exist to patch a video platform Sonara does not use.
- **No visualizer requiring microphone permission** (RiMusic): permission cost and battery cost for decoration.
- **No feature sprawl** (Retro/OpenTune risk): every feature must serve online MP3 + lyrics + local library.
- **No copied code, design, name, logo or assets** from any studied app; GPL-3.0 code is not lifted into Sonara.

## 3. Legal online MP3 sources — verified

Rule for v1: a source ships only if it works **without embedded secrets or paid keys**, its terms allow a
third-party player, playback is a real MP3 stream, and failure is graceful. Live checks below were run
2026-12-24 via browser fetch of the actual endpoints; responses quoted are what came back.

Note on CORS for the web demo: playing a cross-origin MP3 in an `<audio>` element does **not** require CORS;
CORS is only needed for `fetch()` of metadata and for WebAudio analysis. So metadata CORS matters, stream CORS
mostly does not (unless Sonara adds a web visualizer — it should not).

### 3.1 Internet Archive audio — LIVE IN V1

- **API, no key:** `GET https://archive.org/advancedsearch.php?q=...&fl[]=identifier&fl[]=title&fl[]=creator&fl[]=licenseurl&rows=N&page=P&output=json`
  for search; `GET https://archive.org/metadata/{identifier}` for full item metadata + file list. Reads need no
  key or account (IA-S3 keys are only for uploads). Send a descriptive `User-Agent`; honour 429/`Retry-After`;
  no numeric rate limit is published (https://agentapilist.com/agent-tools/internet-archive-api/, checked
  2026-11-02 there; re-verified live below).
- **Live check 2026-12-24:** `advancedsearch.php?q=mediatype:audio AND collection:netlabels` returned
  `numFound: 77609` with docs carrying `identifier`, `title`, `creator`, `licenseurl` (e.g. CC BY-NC-ND 3.0).
  `metadata/humanfobia-singles` returned per-file entries with `format: "VBR MP3"`, `length` (seconds), `title`,
  `creator`, `album`, `track`, `genre`, `size` — i.e. tidy track-level metadata inside an album item.
- **Stream URL pattern:** `https://archive.org/download/{identifier}/{filename}` (URL-encode the filename).
  Range requests work (206 + `content-range`), so seeking works; MP3 serves as `audio/mpeg`
  (https://raw.githubusercontent.com/fuzheado/wikibento/main/docs/INTERNET-ARCHIVE.md, measured 2026-09-15).
  Prefer files whose `format` contains `MP3` (usually `VBR MP3`); many items also carry Ogg derivatives.
- **CORS:** `advancedsearch.php` and `metadata/{id}` are CORS `*` (same source as above) — web demo can call
  them directly.
- **Collections that matter:** Netlabels (complete, freely downloadable/streamable, often CC-licensed virtual
  label catalogues), Live Music Archive / etree (concert recordings with artist permission; 300,000+ recordings
  per https://blog.archive.org/category/live-music-archive-2/), 78 RPMs and Cylinder Recordings / Great 78
  (early-20th-century; note the 2023 UMG/Concord suit over Great 78 — do not make it a default shelf), plus the
  general Audio Archive (music, old-time radio, readings, user uploads). Collection descriptions:
  https://blog.archive.org/2022/02/03/new-additions-january-2022/
- **Terms/licence:** access is at no cost; use of collection material must be noninfringing or fair use; where an
  item declares a Creative Commons or other licence, use it under that licence; credit the Archive as source
  (https://agentapilist.com/agent-tools/internet-archive-api/). Licensing is **per item** — public domain, CC
  variants, taper-permitted live recordings, and items with no clear licence all coexist. Public availability
  alone is not permission; uploader-supplied metadata is not proof of ownership
  (https://chunky.fm/docs/developers/examples/download/).
- **Sonara rules:** default search filters to items that name a licence (`licenseurl` present) in curated
  collections (netlabels, etree/Live Music Archive first); show the licence on the album/track screen and link
  the item page; attribution line in-app; stream-only by default, download only where the item licence clearly
  allows it. Catalogue honesty: items are albums/concerts, not tidy singles; relevance for mainstream music
  discovery is uneven. It is a deep legal archive, not a chart catalogue.

### 3.2 Audius — LIVE IN V1 (verified, with gating filter)

- **API, no key:** public REST API; every request carries a self-chosen `app_name` query parameter (a courtesy
  identifier you invent, e.g. `app_name=Sonara` — not a registered key; missing it returns 400)
  (https://bytetools.bytevancer.com/public-apis/music/audius-api, endpoint tested 2026-08-21 there).
  Official docs: https://docs.audius.co/sdk/tracks/
- **Discovery host:** canonical start is `GET https://api.audius.co`, which historically returned healthy
  discovery-node hostnames. **Live check 2026-12-24:** it returned `{"data":["https://api.audius.co"],...}` —
  i.e. currently just itself — while `https://discoveryprovider.audius.co/v1/...` answered normally. Sonara
  should fetch the host list, fall back to `discoveryprovider.audius.co`, and fail over across hosts rather
  than hard-coding one node (nodes are independently operated and go down individually).
- **Endpoints:** `GET {host}/v1/tracks/trending?app_name=Sonara` (optional `genre`, `time`),
  `GET {host}/v1/tracks/search?query=...&app_name=Sonara`, `GET {host}/v1/tracks/{id}?app_name=Sonara`,
  stream via `GET {host}/v1/tracks/{id}/stream?app_name=Sonara` (302 to a creator-node `cidstream` URL; the
  stream is a 128 kbps MP3 re-encode per https://fshy.ajam.dev/p/audius/, probed 2026-10-21). Track payloads
  also embed a signed `stream.url` + `mirrors` when the track is freely streamable — prefer re-resolving via
  `/stream` at play time, since signed URLs carry timestamps.
- **Live check 2026-12-24:** trending and search (`query=lofi`, `app_name=SonaraResearch`) both returned real
  tracks with `id` (short string — use this, not numeric `track_id`), `title`, `duration`, `genre`, `artwork`
  (150/480/1000 + mirrors), `play_count`, `is_streamable`, `is_downloadable`, `license`, and user/handle.
  **Critical finding:** the #1 trending track was `is_stream_gated: true` with `access.stream: false` and
  `stream: null` (paid USDC purchase condition), while ungated tracks carried a signed `stream.url` and
  `access.stream: true`. Sonara must filter to `is_streamable && !is_stream_gated && access.stream` (or handle
  the gated error gracefully) — never show a play button that cannot play.
- **Terms/licence:** since July 2025, API Terms + an Open Music License govern third-party API use; tracks
  default to "All Rights Reserved" with **API access on unless the artist opts out**, and artist restrictions
  carry over to the API (https://blog.audius.co/posts/audius-terms-of-service-update,
  https://marcus.audius.co/documents/ApiTerms.pdf). Per-track `license` field varies (`All rights reserved`,
  `Attribution CC BY`, or `null` in live payloads). Sonara rules: stream only through the API, respect
  gated/opted-out tracks, show artist + licence, link back to the Audius permalink, download only when
  `is_downloadable` is true and the licence allows it. Do not cache/re-host audio.
- **CORS:** not verified in this pass — **flagged unverifiable**; the web demo must test metadata fetch and
  `<audio>` playback against the chosen host before claiming web Audius support. Android is unaffected.
- **Catalogue honesty:** artist-uploaded, electronic/hip-hop heavy; real current music, but not the mainstream
  chart catalogue, and some trending items are DJ mixes (one live trending item was 3,529 s long) or gated.

### 3.3 Legal MP3 radio streams (radio-browser.info) — verified, roadmap (cut from v1)

- **API, no key:** community directory of internet radio stations; free, no key/account, CORS `*`, JSON.
  Clients must send a descriptive `User-Agent`, discover a mirror (`https://all.api.radio-browser.info/json/servers`)
  instead of hard-coding one, filter `hidebroken=true`, play `url_resolved`, and register each play via
  `/json/url/{stationuuid}` (https://endtime-instruments.org/free-datasets/d/radio-browser,
  https://apiopedia.sayshan.com/apis/radio-browser).
- **Endpoints:** base `https://de1.api.radio-browser.info/json` (mirror example); `/stations/search`
  (name/tag/country/language/codec/bitrate), `/stations/bycountrycodeexact/{code}`, `/stations/topclick/{n}`,
  `/countries`, `/tags`, `/languages`, `/stats`, `/url/{uuid}`.
- **Live check 2026-12-24:** `/json/stations/bycountry/bangladesh?limit=3` returned real MP3 stations
  (codec `MP3`, 128 kbps, `lastcheckok: 1` same-day) with `url_resolved` stream URLs. First research pass
  (same date) found 31 Bangladesh stations and 70,679 stations globally via `/json/stats`; top BD streams were
  mostly HTTPS MP3 at 64–192 kbps, a few plain HTTP (Android cleartext / web mixed-content: prefer HTTPS,
  warn/skip HTTP on web).
- **Terms posture:** directory data is open/public-domain-described; use in free and non-free software is
  allowed; credit radio-browser.info in-app. The directory only lists stations — audio comes directly from
  each station, which holds rights to its broadcast. Sonara never records or re-streams, and shows no skip
  button for live radio (there is no next track).
- **Role in Sonara:** roadmap complement, not v1 core — live Bangla/global radio beside on-demand MP3 was cut to keep v1 focused on MP3 plus lyrics. Lyrics do not apply
  to radio; the player shows station, codec/bitrate and ICY title if present.

### 3.4 Jamendo — CUT from v1, roadmap only

- Real catalogue of CC-licensed independent music with streamable MP3, **but** the API requires a registered
  `client_id` per application; credentials are strictly personal and must not be shared/disclosed; free use is
  non-commercial only (35,000 requests/month); artists + Jamendo must be credited with links; apps must not be
  designed to cache content or offer offline access (https://devportal.jamendo.com/API_TERMS_OF_USE,
  https://agentgid.com/assets/jamendo/).
- Embedding a `client_id` in an open-source APK/web demo effectively publishes it, violating the
  non-disclosure term. Roadmap only with a registered app, a non-commercial guarantee, and a server-side proxy
  or user-supplied ID — never a scraped/borrowed ID. (One Play-store "YMusic" variant claims Jamendo-API
  streaming; that is their registration, not a route Sonara can copy.)

### 3.5 ccMixter — ROADMAP

- **API, no key:** legacy Query API, `GET https://ccmixter.org/api/query?f=json&tags=ambient&limit=2`
  (docs: https://ccmixter.org/query-api). **Live check 2026-12-24:** returned real uploads with
  `license_name`/`license_url`, `file_page_url`, and `files[]` with `download_url`
  (`https://ccmixter.org/content/{user}/{file}.mp3`), `mime_type: audio/mpeg`, duration and size.
- **Why not v1:** catalogue is a remix community — samples, stems, a cappellas and remixes, much of it
  BY-NC (both live results were Attribution-Noncommercial); finished-song discovery is weaker than
  Archive/Audius; third-party reports conflict on hotlinking (direct `download_url` GET returning 403 without a
  Referer in some integrations) and the API has shown internal errors (a 2026-12-23 error page is indexed at
  https://ccmixter.org/api/query?limit=12&paging=off&mixup=50&f=atom). CORS unverified. Roadmap as a
  "remixes & samples" shelf with licence filtering (`lic=open`-style queries) once stream reliability is
  device-tested.

### 3.6 Free Music Archive — CUT

- FMA **shut down its API** due to server load; it prohibits hotlinking (playing FMA-hosted music directly),
  unapproved scraping, and forwarding user search queries to its search engine
  (https://freemusicarchive.org/app-developers). There is no legal keyless route into a third-party player.
  Cut entirely; do not scrape. (Its historical catalogue partly lives on in Internet Archive collections,
  which Sonara already uses legally.)

### 3.7 Other routes considered and parked

- **Podcasts (iTunes Search + RSS):** keyless and legal (first pass verified the route), but the scope lock is
  an MP3 music player with lyrics; podcasts are roadmap, not v1. Direct paste-RSS can return later without a
  directory.
- **User's own server (Subsonic/Navidrome/Jellyfin):** cleanest "online library" legally, but needs credential
  handling and error states for home servers that are off. Roadmap ("connect your server", Subsonic first);
  credentials on-device only, never in code/logs/exports.
- **Official YouTube embed:** the only sanctioned YouTube playback is the visible embedded player with YouTube
  controls/branding; it cannot be audio-only, hidden, background or lock-screen, and cannot join Sonara's
  queue/EQ/notification system. Skip; mention YouTube only to explain the boundary.

## 4. Lyrics

Lyrics are a headline feature, not a tab buried in a menu. Four sources, in priority order: sidecar `.lrc`,
embedded ID3 lyrics, LRCLIB lookup, plain-text fallback. Every state (synced, plain, instrumental, not found,
offline) gets a designed screen — never a blank page.

### 4.1 LRC format

- Plain text, one timestamp per line: `[mm:ss.xx]Lyric text` (hundredths; thousandths `[mm:ss.xxx]` also occur —
  accept both, plus `[mm:ss.x]`). No end time: a line stays current until the next begins. Repeated lines may
  carry several stamps (`[00:21.10][01:05.30]Chorus`). A stamp with no text marks an instrumental break.
  Header ID tags: `[ti:]` title, `[ar:]` artist, `[al:]` album, `[by:]` maker, `[length:]`, and `[offset:+500]`
  shifting all times by milliseconds. Enhanced LRC adds word timestamps in angle brackets
  (`[00:12.40]First <00:12.90>line`) — parse word timing when present, degrade to line timing otherwise.
  LRC has no formal specification and no mandated encoding: decode UTF-8 first, fall back gracefully, and
  render Bangla script with proper font fallback. (https://suenavus.com/luma/en/blog/lyrics-formats-explained/,
  https://raykaft.com/blog/synced-lyrics-lrc-files, https://www.lacuna.fm/blog/how-to-make-an-lrc-file)

### 4.2 Embedded ID3 lyrics (local MP3)

- **USLT** ("unsynchronised lyrics") is the universal MP3 lyrics frame: language code + description + text.
  Despite the name, many tools store full LRC text with timestamps inside USLT — Sonara must detect timestamps
  and treat it as synced. **SYLT** is the binary synchronised frame (millisecond or MPEG-frame timestamps);
  support is low in the wild — read it if present, never require it. FLAC/Ogg use `LYRICS`/`UNSYNCEDLYRICS`
  Vorbis comments; M4A uses `©lyr`. (https://suenavus.com/luma/en/blog/lyrics-formats-explained/,
  https://mp3tagpro.com/blog/how-to-embed-lyrics-in-mp3-uslt-sylt/)

### 4.3 Sidecar .lrc

- A `.lrc` file with the same basename beside the MP3 is the most common way synced lyrics are shared
  (Gramophone treats .lrc as first-class). On local import, match sidecars by basename (case-insensitive);
  also allow manual "attach lyrics file" per track. Sidecar wins over embedded when both exist (it is the
  user's explicit choice), with a per-track source label shown in the lyrics screen.

### 4.4 LRCLIB API — LIVE IN V1

- **Free, no API key.** Host `https://lrclib.net`; CORS-enabled (`Access-Control-Allow-Origin: *`), so the web
  demo can call it directly. Clients must set a descriptive `User-Agent` (app name, version, project link or
  email) and behave considerately; rate limits exist and may change (https://lrclib.net/docs).
- **Endpoints:**
  - `GET /api/get?track_name=...&artist_name=...&album_name=...&duration=SECONDS` — best match for a track
    signature; title+artist required, album+duration recommended; duration must match within ±2 s; 404 if no
    match (a background fetcher may add it later, so retry on a later play is worthwhile).
  - `GET /api/search?q=...` or `?track_name=...&artist_name=...` — fuzzy search, max 20 results, no pagination.
  - `GET /api/get/{id}` — record by LRCLIB ID (from search results).
  - `POST /api/publish` exists (anonymous, experimental) — **not** in v1 scope; Sonara reads only.
- **Response fields:** `id`, `trackName`, `artistName`, `albumName`, `duration`, `instrumental`,
  `plainLyrics`, `syncedLyrics` (LRC text with `[mm:ss.xx]` per line; null when nobody contributed a synced
  version — fall back to `plainLyrics`). Newer records may also carry word-level timing (`hasWordSync`,
  `lyricsfile`) — use when present, never require.
- **Live check 2026-12-24:** `GET https://lrclib.net/api/search?q=still+alive` returned records with
  `plainLyrics`, `syncedLyrics` in LRC form, `duration`, `instrumental: false` and word-sync data — the route
  works exactly as documented, keyless.
- **Matching strategy in Sonara:** exact `/api/get` first (title/artist/album/duration from ID3 or source
  metadata); on 404, `/api/search` and pick by closest duration + title/artist similarity, showing "lyrics may
  not match this version" when confidence is low; never silently show another song's lyrics as certain.
- **Bangla coverage honesty:** LRCLIB is crowdsourced; coverage is strong on popular (mostly English) tracks and
  patchy on obscure/non-English music. Bengali lyrics do exist in the database (third-party tools document
  Bengali search/rendering against LRCLIB, e.g. https://smanahian.com/projects/side-quests/), but Sonara must
  not promise Bangla synced lyrics for arbitrary local files. The honest UX: try LRCLIB, honour sidecar/embedded
  first, and make "add your own .lrc" one tap away. Lyrics text itself is crowdsourced and unlicensed by
  publishers — display in-player with source credit, do not bundle/redistribute a lyrics database.

### 4.5 Lyrics presentation + caching

- **Presentation (the "beautiful" requirement):** full-screen lyrics mode from the player; current line large
  and bright on pure black, neighbours dimmed with distance-based opacity/scale; smooth auto-scroll that eases
  the active line to a fixed anchor (never jump-cuts); tap a line to seek; long-press for offset adjustment
  (±0.5 s steps, stored per track); word-highlight only when word timing truly exists; plain lyrics scroll
  manually with verse spacing preserved; instrumental shows a designed state, not an error.
- **Caching:** cache LRCLIB results on-device keyed by (normalised title, artist, album, duration bucket) with
  the LRCLIB `id`; cache negative results briefly (e.g. re-check after days, since LRCLIB's fetcher adds
  missing tracks); lyrics cache is tiny text — keep it, it is not audio caching. User-attached/edited lyrics
  always win over cache and are included in export.

## 5. Playback and library technology

### 5.1 just_audio + audio_service

- `just_audio` is the standard Flutter audio engine (ExoPlayer on Android): gapless playlists, clipping, looping,
  shuffle, speed and pitch, position/buffered streams (https://pub.dev/packages/just_audio/versions/0.9.13).
- Background playback, lock-screen/notification/headset controls come from pairing it with `audio_service`
  (or `just_audio_background`); `audio_session` handles interruptions such as calls (same source). Android
  requires a `mediaPlayback` foreground service + `FOREGROUND_SERVICE_MEDIA_PLAYBACK` permission on modern
  targets; a correctly built foreground media session is exempt from the heaviest Doze restrictions, while
  aggressive OEM battery managers remain the usual cause of background kills
  (https://androxus.com/blogs/does-background-video-save-battery).
- Equalizer/volume boost are Android-only in just_audio's feature table; ship EQ presets on Android and hide the
  control elsewhere rather than faking it.
- Web demo limits: no true background/lock-screen controls, no equalizer, autoplay restrictions, HTTP streams
  blocked as mixed content. The demo must say so plainly.

### 5.2 Local library: file import first, MediaStore opt-in

- Scoped storage (Android 10+) ended direct file-path access; official routes are MediaStore queries or the
  Storage Access Framework picker
  (https://www.bigiron.cc/guides/building-a-self-hosted-spotify-style-android-music-player-on-mediastore).
- MediaStore: `READ_MEDIA_AUDIO` on Android 13+, `READ_EXTERNAL_STORAGE` before
  (https://awakewiki.org/permissions/storage/read-media-audio/). Whole-device library, but a broad permission,
  voice-recording/ringtone clutter unless filtered, and metadata quality is whatever Android extracted.
- File import / SAF: user picks files/folder, **no storage permission at all**, same flow in spirit on web.
- **v1:** file import first (zero scary permission), opt-in "scan device" MediaStore action behind the runtime
  permission. Store content URIs, not deprecated paths; filter short clips by default with a setting to show
  them; read ID3 (title/artist/album/genre/year/track, artwork, USLT/SYLT) at import; filename-as-title fallback.

## 6. Battery, motion and dark-black design evidence

### 6.1 Dark black AMOLED — what the evidence actually says

- On OLED/AMOLED each pixel emits its own light; a true-black pixel is off and draws close to no power. On LCD
  the backlight stays on, so dark themes save almost nothing.
- Purdue University (Dash & Hu, ACM MobiSys 2021), measuring six popular apps on four OLED phones: switching
  light → dark saved **3–9% of total phone power at 30–50% brightness** and **39–47% at 100% brightness**.
  Brightness dominates: dropping 100% → 50% cuts OLED panel power roughly 10×
  (https://www.tryreclaim.io/blog/does-dark-mode-save-battery-android/,
  https://powermatters.org/does-dark-mode-save-battery/).
- Design consequences for Sonara: pure black `#000000` backgrounds (not dark grey) for player/lyrics/library;
  artwork is the main bright element — offer a "dim artwork" / artwork-off lyrics mode; avoid large bright
  gradients and blur-heavy surfaces; keep accent colour to small elements (progress, active lyric, icons);
  never claim a fixed battery percentage in marketing — claim the mechanism and the measurements above.
  OpenTune's true-black AMOLED player and RiMusic's PureBlack theme show users actively seek this.

### 6.2 Lowest battery drain — playback path rules

- **Screen off is the biggest saver:** background audio via foreground media service + notification controls so
  the display can sleep; audio-only streams (128 kbps Audius MP3, chosen-bitrate radio) instead of anything
  video-shaped (https://androxus.com/blogs/does-background-video-save-battery).
- **No polling:** position updates from the player stream, throttled for UI (lyrics line changes and progress
  bar do not need 60 fps rebuilds); feed/subscription refresh on open and on demand, never a background timer;
  no analytics/ads SDKs phoning home.
- **Network discipline:** show stream bitrate before play; prefer low-bitrate radio on mobile data (64 kbps ≈
  29 MB/hour, 192 kbps ≈ 86 MB/hour — arithmetic); cache artwork at display size; cache audio only where
  licence/terms allow (local files already owned; Audius/Archive per Section 3 rules; radio never).
- **Decode discipline:** hardware MP3 decode via ExoPlayer; no visualizer, no microphone permission, no
  always-on animations; stop the foreground service after extended pause with no interaction.
- **OEM killers:** contextual one-time hint (battery setting → Unrestricted) when background playback is
  interrupted; do not demand the exemption up front.

### 6.3 Smooth Android transitions — motion system

- Material motion patterns: **container transform** (mini-player → full player, card → album/artist page),
  **shared axis** (tab/step navigation), **fade through** (unrelated top-level swaps), **fade** (menus/dialogs)
  (https://m2.material.io/develop/android/theming/motion).
- Duration/easing tokens: small utility 50–200 ms, entering/exiting/expanding 250–400 ms, large/full-screen
  450–600 ms; `standard` cubic-bezier(0.2, 0, 0, 1) for in-place changes, emphasized curves for large
  transitions; larger area/farther travel = longer duration
  (https://github.com/danieldevfull/material-design-3-skill/blob/HEAD/material-design-3/references/motion.md).
- Sonara specifics: mini-player expands with a container transform (artwork, title and progress travel, nothing
  teleports); lyrics auto-scroll eases, never jumps; list → detail uses shared artwork; queue sheet slides
  with the player's own gesture; every animation is interruptible and respects the system animator-duration
  scale / reduced-motion setting; animations run on transform/opacity only (no layout thrash, no blur) so a
  low-end phone holds frame rate. Smooth is a performance budget, not decoration.

## 7. Bangladesh / mobile-first considerations

- **Data is expensive where it matters.** Reporting in Nov–Dec 2025: small data packs rose sharply (e.g.
  Grameenphone 4GB/7-day from Tk65 to Tk148 within a year; Banglalink 2GB/7-day from Tk50 to Tk149), hitting
  students and low-income users hardest (https://tob.news/75-hit-by-higher-mobile-data-costs/). Roughly half of
  Bangladeshis were still offline at individual level in late 2025 (48.9% internet users aged 5+), while 72.4%
  of households own a smartphone
  (https://www.thedailystar.net/business/news/half-bangladeshis-still-offline-despite-rapid-digital-expansion-4062451).
- Design consequences: offline/local is first-class, not a fallback; bitrate shown before play; low-bitrate
  preference on mobile data; never auto-play online content on launch; "download on Wi-Fi" explicit where
  downloads are allowed at all.
- **Low-end phones:** entry smartphones in Bangladesh start around Tk7,399 (~US$60) in 2026 affordability
  research (https://globaldigitalinclusion.org/wp-content/uploads/2026/10/India-Pakistan-Bangladesh-overview.pdf).
  Keep the APK small (per-ABI splits), paginate lists, decode artwork at display size, test on a 2–3 GB RAM
  device class. A passing build is not proof — device testing is.
- **Bangla metadata:** names arrive in Bangla script, Roman Bangla and English mixed (seen live in radio-browser
  BD results). Render Bangla script correctly (font fallback, no tofu), search across scripts where feasible
  (tag/language filters: `bengali`, `bangla`), sorting must not break Bangla-script names. UI language: English
  first, Bangla UI as fast follow; never Banglish in code or strings.
- **Connectivity reality:** intermittent signal and captive portals are normal. Every online screen needs
  loading, empty, offline and error states with retry; feed renders from cache instantly; a stalled stream
  recovers or fails with a clear message and a one-tap alternative. Local playback is never blocked by network.

## 8. Feature scope mapped to researched needs

| # | Feature | Researched need / source of the idea |
|---|---|---|
| 1 | Online MP3 search + trending (Audius) and archive search (Internet Archive) | Scope lock; verified keyless sources (Section 3) |
| 2 | Synced lyrics everywhere: LRCLIB + sidecar .lrc + embedded USLT/SYLT | OpenTune/RiMusic/Gramophone lyrics bar; LRCLIB verified (Section 4) |
| 3 | Subscriptions/follows (artists, collections, stations) with local feed, no account | NewPipe subscribe-without-account + feed/groups |
| 4 | Live MP3 radio: Bangladesh row, country/tag/language browse, top stations | radio-browser verified; AIMP/Musify prove radio belongs in a music player |
| 5 | Local MP3 library import (+ opt-in MediaStore scan), ID3 + artwork | Retro/Auxio/Gramophone library; scoped-storage rules |
| 6 | Original synthesized demo tracks bundled (with demo lyrics) | Playable instantly, zero copyright risk, offline + lyrics proof |
| 7 | Play queue: enqueue anywhere, reorder, save queue as playlist, multiple queues | NewPipe enqueue; Retro drag-sort; Musicolet/OuterTune multiple queues |
| 8 | Playlists + bookmarks (tracks/albums/stations) | LibreTube playlists + playlist bookmarks |
| 9 | Favourites + history (played + searched), recently/most played, stats | Every studied player; RiMusic statistics; Retro smart playlists |
| 10 | Background playback + notification/lock-screen/headset controls | Core NewPipe/YMusic promise; audio_service + mediaPlayback service |
| 11 | Mini-player → full player container transform, pure-black AMOLED | InnerTune/OpenTune player; Section 6 evidence |
| 12 | Sleep timer, speed/pitch, EQ presets (Android; honest absence elsewhere) | Retro/Oto/Musify; Poweramp/AIMP expectations |
| 13 | Licence + attribution display per online track/album; source links | Archive/Audius per-item licensing (Section 3) |
| 14 | Download/cache only where licence/terms allow; radio never | Jamendo/FMA lessons; Audius `is_downloadable`; Archive licence |
| 15 | Export/import follows, playlists, history, lyrics offsets (file) | NewPipe backup model; no-account portability |
| 16 | Data-saver: bitrate labels, low-bitrate preference, Wi-Fi-only downloads | Bangladesh data costs (Section 7) |
| 17 | Graceful offline/error/gated states everywhere, cached feed | Intermittent connectivity; Audius gated tracks; dead radio streams |
| 18 | No account, no ads, no tracking; minimal permissions | Musicolet trust signal; NewPipe/LibreTube posture |

## 9. Risks and non-goals

**Non-goals (explicit):** no video; no YouTube/YouTube Music fetching, extraction, downloading, caching or
background-play workarounds; no bundled copyrighted music (demo tracks are original synthesized audio only);
no account, cloud sync or social features; no ads or analytics; no copied branding/code/assets from studied
apps; no scraping of catalogues that offer no API or prohibit it (Free Music Archive); no embedded API secrets.

**Risks:**

- **Catalogue expectation risk (the big one):** legal catalogues are not Spotify/YouTube catalogues. Audius is
  artist-uploaded and electronic/hip-hop heavy with some gated/mix content; Internet Archive is a deep archive
  of netlabel/live/old recordings, not current chart music; Bangladesh radio is ~31 stations. The app and
  README must say this plainly and early, with legal sources + lyrics + local library as the positive story.
- **Gated/unplayable online tracks:** Audius trending already contains paid-gated items (verified live).
  Filter `is_streamable && !is_stream_gated && access.stream`; a play button must always play.
- **Licence mistakes:** per-item/per-track licences (Archive, Audius, ccMixter) displayed and respected; when
  in doubt, stream-only or exclude. Archive metadata is uploader-supplied, not proof of ownership.
- **Third-party terms/hosts can change:** Audius discovery hosts, LRCLIB rate limits, radio-browser mirrors,
  Archive availability. Keep each source behind an adapter so one can be removed without breaking the app;
  re-check terms before each release.
- **Lyrics mismatch/coverage:** wrong-version lyrics and thin Bangla coverage (Section 4.4). Confidence labels,
  duration matching, sidecar/embedded priority, easy manual attach.
- **Dead/stale streams and HTTP-only stations:** health-filter, prefer HTTPS, clear error + alternatives; web
  demo cannot play HTTP streams (mixed content) and must say so. Audius web CORS is unverified — test before
  claiming.
- **OEM battery killers** breaking background playback: foreground service done properly, contextual guidance,
  honest support docs.
- **Flutter size/performance on low-end phones:** per-ABI APKs, lean dependencies, transform/opacity-only
  animation, profile on low-RAM hardware.
- **Metadata mess:** missing/duplicated tags, Bangla/Roman/English mixtures, MediaStore clutter. Filters,
  filename fallback, user-editable display names (roadmap tag editing).

## 10. Sources

All accessed 2026-12-24. Live endpoint checks run the same date: Internet Archive advancedsearch + metadata,
Audius trending + search + `api.audius.co`, LRCLIB search, radio-browser Bangladesh stations, ccMixter query.
GitHub stars/licences for the first-pass repos via GitHub API the same date; OuterTune/OpenTune/Musify figures
from the dated web sources cited in Section 2.1. Unverifiable items are labelled in the text (RiMusic stars,
YMusic provenance, Audius/ccMixter CORS, closed-source store ratings).

- Players: https://github.com/TeamNewPipe/NewPipe https://github.com/libre-tube/LibreTube
  https://github.com/z-huang/InnerTune https://github.com/outertune/outertune
  https://unclouded.app/apps/outertune https://github.com/justshivv/Opentune
  https://bestgithubrepositories.com/justshivv/Opentune https://gh-trending.bintini.com/repo/justshivv/Opentune
  https://alternativeto.net/software/opentune-1/about/ https://github.com/vfsfitvnm/ViMusic
  https://github.com/fast4x/RiMusic https://rimusic.app https://github.com/gokadzev/Musify
  https://bestgithubrepositories.com/gokadzev/Musify https://ymusic.click/ymusic-features/
  https://github.com/RetroMusicPlayer/RetroMusicPlayer https://github.com/OxygenCobalt/Auxio
  https://github.com/OxygenCobalt/Auxio/wiki/Why-Are-These-Features-Missing%3F
  https://github.com/FoedusProgramme/Gramophone https://f-droid.org/packages/org.akanework.gramophone/
  https://play.google.com/store/apps/details?id=com.piyush.music&hl=en_US https://github.com/videolan/vlc
  https://www.itechguides.com/the-best-music-player-apps-for-android-in-2026/
  https://www.itechguides.com/6-best-mp3-player-apps-for-android/ https://soundmavericks.com/best-android-music-players/
- Internet Archive: https://agentapilist.com/agent-tools/internet-archive-api/
  https://raw.githubusercontent.com/fuzheado/wikibento/main/docs/INTERNET-ARCHIVE.md
  https://chunky.fm/docs/developers/examples/download/
  https://blog.archive.org/2022/02/03/new-additions-january-2022/
  https://blog.archive.org/category/live-music-archive-2/
  Live: `https://archive.org/advancedsearch.php?q=mediatype:audio AND collection:netlabels` (numFound 77,609),
  `https://archive.org/metadata/humanfobia-singles`
- Audius: https://docs.audius.co/sdk/tracks/ https://bytetools.bytevancer.com/public-apis/music/audius-api
  https://blog.audius.co/posts/audius-terms-of-service-update https://marcus.audius.co/documents/ApiTerms.pdf
  https://fshy.ajam.dev/p/audius/
  Live: `https://api.audius.co`, `https://discoveryprovider.audius.co/v1/tracks/trending?app_name=...`,
  `https://discoveryprovider.audius.co/v1/tracks/search?query=lofi&app_name=...`
- Radio: https://endtime-instruments.org/free-datasets/d/radio-browser
  https://apiopedia.sayshan.com/apis/radio-browser
  Live: `https://de1.api.radio-browser.info/json/stations/bycountry/bangladesh?limit=3`
- Jamendo: https://devportal.jamendo.com/API_TERMS_OF_USE https://agentgid.com/assets/jamendo/
- ccMixter: https://ccmixter.org/query-api Live: `https://ccmixter.org/api/query?f=json&limit=2&tags=ambient`
- Free Music Archive: https://freemusicarchive.org/app-developers
- Lyrics: https://lrclib.net/docs Live: `https://lrclib.net/api/search?q=still+alive`
  https://suenavus.com/luma/en/blog/lyrics-formats-explained/ https://raykaft.com/blog/synced-lyrics-lrc-files
  https://www.lacuna.fm/blog/how-to-make-an-lrc-file
  https://mp3tagpro.com/blog/how-to-embed-lyrics-in-mp3-uslt-sylt/ https://smanahian.com/projects/side-quests/
- Playback/library: https://pub.dev/packages/just_audio/versions/0.9.13
  https://awakewiki.org/permissions/storage/read-media-audio/
  https://www.bigiron.cc/guides/building-a-self-hosted-spotify-style-android-music-player-on-mediastore
- Battery/motion/dark: https://www.tryreclaim.io/blog/does-dark-mode-save-battery-android/
  https://powermatters.org/does-dark-mode-save-battery/
  https://androxus.com/blogs/does-background-video-save-battery https://m2.material.io/develop/android/theming/motion
  https://github.com/danieldevfull/material-design-3-skill/blob/HEAD/material-design-3/references/motion.md
- YouTube boundary: https://wbcomdesigns.com/youtube-to-mp3-convertors/ https://github.com/kevinmthau/listen-later
  https://github.com/brittain9/speech-kit-obsidian-plugin/blob/HEAD/docs/research/youtube-transcription-acquisition.md
- Streaming/local-first: https://scoredapps.com/apps/spotify-music-and-podcasts/
  https://www.techupsider.com/reviews/spotify https://droidgetly.com/spotify-free-vs-premium-on-android/
  https://checkthat.ai/brands/spotify/reviews https://livingmethod.com/self-hosted-music-streaming-kima/
  https://getdigr.app/blog/what-local-first-means-for-a-music-player/
  https://news.ycombinator.com/item?id=44062227 https://news.ycombinator.com/item?id=45645510
- Bangladesh context: https://tob.news/75-hit-by-higher-mobile-data-costs/
  https://www.thedailystar.net/business/news/half-bangladeshis-still-offline-despite-rapid-digital-expansion-4062451
  https://globaldigitalinclusion.org/wp-content/uploads/2026/10/India-Pakistan-Bangladesh-overview.pdf

# Sonara demo tracks

Sonara is an online MP3 player with beautiful synced lyrics, in a
true-black AMOLED theme. These three original demo tracks ship with it so
the player — and the synced-lyrics view — has something real to play right
away. They are free to redistribute with the app.

| File | Title | Length | Style |
| --- | --- | --- | --- |
| `midnight-drive.mp3` | Midnight Drive (Demo) | 0:58 | Chill synth: pads, arpeggio, soft bass and a light pulse |
| `monsoon-morning.mp3` | Monsoon Morning (Demo) | 0:53 | Soft plucks over warm pads with a gentle rain-like shaker |
| `focus-flow.mp3` | Focus Flow (Demo) | 0:58 | Ambient pads with a slow, sparse top line, no drums |

## Lyrics

Each track has original English lyrics written for this project (10 lines
per track, matching the mood of the music), shipped two ways:

- Synced sidecar files — `midnight-drive.lrc`, `monsoon-morning.lrc`,
  `focus-flow.lrc` — with `[mm:ss.xx]` timestamps spread across the track
  (first line at 0:04, last line ending 5 seconds before the track does).
- Embedded in the MP3 itself as the lyrics tag, alongside title, artist
  ("Sonara Demo") and album ("Sonara Demo Tracks").

The tracks are instrumental demos; the lyrics exist so the synced-lyrics
experience can be tried immediately, line by line, exactly as it works for
online MP3s with lyrics.

Each track also has matching 600x600 flat geometric cover art on a pure
black (`#000000`) background (`midnight-drive.png`, `monsoon-morning.png`,
`focus-flow.png`), embedded in the MP3 as attached cover art.

## How they were made

The tracks are fully synthesized in Python (`assets/brand/generate_assets.py`,
numpy) — sine, triangle and detuned-sine pad voices, pluck and bass tones
with simple envelopes, a soft sine-drop kick and filtered-noise hats, a
touch of feedback echo, soft clipping and loudness normalisation. The chord
progressions, arpeggio patterns, melodies and lyrics are original to this
project. No samples, no loops from sample packs, and no copyrighted
melodies or words are used. The rendered WAVs are encoded to 96 kbps
stereo MP3 with ffmpeg, which also writes the ID3 tags, embedded lyrics
and cover art.

## Regeneration

```sh
python3 assets/brand/generate_assets.py
```

Requires Pillow, numpy, and `ffmpeg` on the PATH (or at `/usr/bin/ffmpeg`).
The script rewrites the MP3s, cover art and `.lrc` files together, with
lyric timestamps recomputed from each track's actual duration.

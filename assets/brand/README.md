# Sonara brand assets

Original flat-design brand assets for Sonara, an online MP3 player with
beautiful synced lyrics, audio only, in a dark black AMOLED theme. No
gradients anywhere, no copied artwork, no emoji. The logo mark is a play
triangle formed by five vertical sound bars of decreasing height inside a
rounded disc: four violet bars and a coral tip bar.

The banner and social preview carry the tagline "Online MP3 player with
beautiful synced lyrics." and the feature chips "Online MP3",
"Synced lyrics" and "True-black AMOLED", on a pure black (`#000000`)
background.

## Palette (dark black flagship theme)

| Role | Hex |
| --- | --- |
| True-black AMOLED base (banner / social / icon backgrounds) | `#000000` |
| Dark surface, subtle elevation | `#101014` |
| Dark surface, elevated (logo disc, chips) | `#17171F` |
| Primary violet | `#8B6CFF` |
| Accent coral | `#FF6B6B` |
| Mint (sparing accents only) | `#34D399` |
| Light surface / white text | `#F6F5FA` |

Typography in the banner and social preview is Lato (Black for the
wordmark, Regular for the tagline, Semibold for the chips), falling back to
DejaVu Sans if Lato is unavailable.

## Files

- `logo.svg` — vector mark, `viewBox="0 0 512 512"`, transparent background.
- `logo-512.png` — 512x512, mark on a pure-black rounded square.
- `banner.png` — 1280x420 README banner: logo, wordmark, tagline
  ("Online MP3 player with beautiful synced lyrics."), feature chips
  ("Online MP3" / "Synced lyrics" / "True-black AMOLED").
- `social-preview.png` — 1280x640 social / Open Graph preview, same
  tagline and chips, larger type.
- `generate_assets.py` — regenerates everything below as well.

Generated outside this folder by the same script:

- Android adaptive icon:
  `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml`,
  `android/app/src/main/res/drawable/ic_launcher_foreground.xml`
  (vector foreground, mark inside the 66dp safe zone of the 108dp canvas),
  `android/app/src/main/res/values/ic_launcher_background.xml`
  (background color `#000000`), plus legacy launcher PNGs in
  `mipmap-mdpi` … `mipmap-xxxhdpi` at 48 / 72 / 96 / 144 / 192 px.
- Web icons: `web/favicon.png` (64x64), `web/icons/Icon-192.png`,
  `web/icons/Icon-512.png`, `web/icons/Icon-maskable-192.png`,
  `web/icons/Icon-maskable-512.png` (maskable: full-bleed black, mark inside
  the central 80% safe circle).
- Demo cover art, tracks and synced `.lrc` lyrics in `assets/demo/`
  (see its README). The demo lyrics are original English words written
  for this project, embedded in each MP3 and shipped as `.lrc` sidecars.

## Regeneration

```sh
python3 assets/brand/generate_assets.py
```

Requires Pillow, numpy, and `ffmpeg` on the PATH (or at `/usr/bin/ffmpeg`).
The script rewrites every file listed above, including the demo tracks.

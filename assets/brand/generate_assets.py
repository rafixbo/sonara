#!/usr/bin/env python3
"""Generate all Sonara brand assets, launcher/web icons, demo covers and
original synthesized demo tracks.

Usage:  python3 assets/brand/generate_assets.py
Requires: Pillow, numpy, ffmpeg/ffprobe on PATH (or /usr/bin/ffmpeg).
Flat design only: no gradients anywhere. Original vector shapes and
original synthesized audio only; no samples, no copied assets.
"""
import math
import os
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

PROJECT = Path(__file__).resolve().parents[2]
BRAND = PROJECT / "assets" / "brand"
DEMO = PROJECT / "assets" / "demo"
RES = PROJECT / "android" / "app" / "src" / "main" / "res"
WEB = PROJECT / "web"

INK = (0, 0, 0)             # #000000 true-black AMOLED base
VIOLET = (139, 108, 255)    # #8B6CFF
CORAL = (255, 107, 107)     # #FF6B6B
MINT = (52, 211, 153)       # #34D399
LIGHT = (246, 245, 250)     # #F6F5FA
DARK_SURFACE = (23, 23, 31)  # #17171F elevated surface (disc/chips)
SURFACE_LOW = (16, 16, 20)   # #101014 subtle elevation
RING = (42, 42, 56)         # #2A2A38 disc ring / chip outline
MUTED = (178, 176, 196)     # tagline text on ink

def hx(c):
    return "#%02X%02X%02X" % c

# ---------------------------------------------------------------- fonts
FONT_CANDIDATES = {
    "black": ["/usr/share/fonts/truetype/lato/Lato-Black.ttf",
              "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"],
    "bold": ["/usr/share/fonts/truetype/lato/Lato-Bold.ttf",
             "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"],
    "semibold": ["/usr/share/fonts/truetype/lato/Lato-Semibold.ttf",
                 "/usr/share/fonts/truetype/lato/Lato-Bold.ttf",
                 "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"],
    "regular": ["/usr/share/fonts/truetype/lato/Lato-Regular.ttf",
                "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"],
}

def font(weight, size):
    for p in FONT_CANDIDATES[weight]:
        if os.path.exists(p):
            return ImageFont.truetype(p, size)
    return ImageFont.load_default()

# ---------------------------------------------------------------- logo mark
# Mark geometry, defined on a 512 canvas: dark disc, five vertical capsule
# bars whose heights step down left-to-right, forming a play triangle.
# First four bars violet, the tip bar coral.
DISC_D = 392.0                      # disc diameter on the 512 canvas
BAR_W = 36.0
BAR_GAP = 18.0
BAR_HEIGHTS = [220.0, 176.0, 132.0, 88.0, 44.0]
BAR_COLORS = [VIOLET, VIOLET, VIOLET, VIOLET, CORAL]
BARS_TOTAL_W = len(BAR_HEIGHTS) * BAR_W + (len(BAR_HEIGHTS) - 1) * BAR_GAP

def draw_mark(draw, cx, cy, disc_d):
    """Draw disc + play bars centred at (cx, cy); disc_d = disc diameter px."""
    s = disc_d / DISC_D
    r = disc_d / 2
    ring_w = max(1.0, 6 * s)
    draw.ellipse([cx - r, cy - r, cx + r, cy + r], fill=DARK_SURFACE,
                 outline=RING, width=int(round(ring_w)))
    x = cx - BARS_TOTAL_W * s / 2
    for h, col in zip(BAR_HEIGHTS, BAR_COLORS):
        bw, bh = BAR_W * s, h * s
        draw.rounded_rectangle([x, cy - bh / 2, x + bw, cy + bh / 2],
                               radius=bw / 2, fill=col)
        x += (BAR_W + BAR_GAP) * s

def supersampled(w, h, draw_fn, bg=None, ss=4):
    img = Image.new("RGBA", (w * ss, h * ss), bg if bg else (0, 0, 0, 0))
    draw_fn(ImageDraw.Draw(img), ss)
    return img.resize((w, h), Image.LANCZOS)

def save(img, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, "PNG", optimize=True)
    print("wrote", path.relative_to(PROJECT), img.size)

def icon_image(size, disc_frac=0.78, rounded=True):
    def draw(d, ss):
        if rounded:
            d.rounded_rectangle([0, 0, size * ss - 1, size * ss - 1],
                                radius=size * ss * 0.22, fill=INK + (255,))
        else:
            d.rectangle([0, 0, size * ss, size * ss], fill=INK + (255,))
        draw_mark(d, size * ss / 2, size * ss / 2, size * ss * disc_frac)
    return supersampled(size, size, draw)

# ---------------------------------------------------------------- SVG
def logo_svg():
    cx = cy = 256.0
    r = DISC_D / 2
    x = cx - BARS_TOTAL_W / 2
    bars = []
    for h, col in zip(BAR_HEIGHTS, BAR_COLORS):
        bars.append(
            f'  <rect x="{x:.0f}" y="{cy - h / 2:.0f}" width="{BAR_W:.0f}" '
            f'height="{h:.0f}" rx="{BAR_W / 2:.0f}" fill="{hx(col)}"/>')
        x += BAR_W + BAR_GAP
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512" width="512" height="512" role="img" aria-label="Sonara logo">
  <title>Sonara</title>
  <circle cx="{cx:.0f}" cy="{cy:.0f}" r="{r:.0f}" fill="{hx(DARK_SURFACE)}" stroke="{hx(RING)}" stroke-width="6"/>
{chr(10).join(bars)}
</svg>
'''
    (BRAND / "logo.svg").write_text(svg)
    print("wrote assets/brand/logo.svg")

# ---------------------------------------------------------------- banners
def chips(d, x, y, ss, labels, height=48, text_size=25):
    dot_colors = [VIOLET, CORAL, MINT]
    f = font("semibold", int(text_size * ss))
    for i, label in enumerate(labels):
        tw = d.textlength(label, font=f)
        w = tw + 78 * ss
        d.rounded_rectangle([x, y, x + w, y + height * ss],
                            radius=height * ss / 2, fill=DARK_SURFACE + (255,),
                            outline=RING + (255,), width=max(1, int(2 * ss)))
        dcx, dcy, dr = x + 30 * ss, y + height * ss / 2, 7 * ss
        d.ellipse([dcx - dr, dcy - dr, dcx + dr, dcy + dr],
                  fill=dot_colors[i % 3] + (255,))
        d.text((x + 48 * ss, y + height * ss / 2), label, font=f,
               fill=LIGHT + (255,), anchor="lm")
        x += w + 18 * ss
    return x

def banner(w, h, logo_d, title_size, tag_size, chip_h, chip_text):
    def draw(d, ss):
        d.rectangle([0, 0, w * ss, h * ss], fill=INK + (255,))
        # flat decorative sound bars along the right edge
        heights = [0.30, 0.52, 0.38, 0.66, 0.46, 0.78, 0.58, 0.40]
        bw = 26 * ss
        for i, frac in enumerate(heights):
            bh = h * ss * frac
            bx = w * ss - (len(heights) - i) * (bw + 16 * ss) - 8 * ss
            col = (22, 22, 30) if i % 3 else (52, 40, 102)
            d.rounded_rectangle([bx, h * ss / 2 - bh / 2, bx + bw,
                                 h * ss / 2 + bh / 2], radius=bw / 2,
                                fill=col + (255,))
        logo_cx = (64 + logo_d / 2) * ss
        draw_mark(d, logo_cx, h * ss / 2, logo_d * ss)
        tx = (64 + logo_d + 56) * ss
        block_h = title_size * 1.18 + tag_size * 1.5 + chip_h
        ty = (h - block_h) / 2 * ss
        d.text((tx, ty), "Sonara", font=font("black", int(title_size * ss)),
               fill=LIGHT + (255,), anchor="la")
        # coral full stop after the wordmark
        tw = d.textlength("Sonara", font=font("black", int(title_size * ss)))
        dr = title_size * ss * 0.085
        dcx = tx + tw + dr * 2.2
        dcy = ty + title_size * ss * 0.86
        d.ellipse([dcx - dr, dcy - dr, dcx + dr, dcy + dr], fill=CORAL + (255,))
        d.text((tx + 4 * ss, ty + title_size * 1.18 * ss),
               "Online MP3 player with beautiful synced lyrics.",
               font=font("regular", int(tag_size * ss)),
               fill=MUTED + (255,), anchor="la")
        chips(d, tx + 4 * ss, ty + (title_size * 1.18 + tag_size * 1.5) * ss,
              ss, ["Online MP3", "Synced lyrics", "True-black AMOLED"],
              height=chip_h, text_size=chip_text)
    return supersampled(w, h, draw, bg=INK + (255,), ss=2)

# ---------------------------------------------------------------- covers
def cover_midnight(d, ss):
    S = 600 * ss
    d.rectangle([0, 0, S, S], fill=INK + (255,))
    rng = np.random.default_rng(7)
    for _ in range(90):  # stars
        x, y = rng.uniform(0, S), rng.uniform(0, S * 0.62)
        r = rng.uniform(1.2, 3.2) * ss
        d.ellipse([x - r, y - r, x + r, y + r], fill=LIGHT + (255,))
    # violet moon disc with coral ring accent
    d.ellipse([S * 0.56, S * 0.10, S * 0.90, S * 0.44], fill=VIOLET + (255,))
    d.ellipse([S * 0.615, S * 0.155, S * 0.845, S * 0.385], fill=INK + (255,))
    # skyline sound bars
    heights = [0.16, 0.26, 0.20, 0.34, 0.24, 0.40, 0.28, 0.18, 0.30, 0.22]
    bw = S * 0.062
    for i, frac in enumerate(heights):
        x = S * 0.07 + i * (bw + S * 0.026)
        col = CORAL if i == 5 else (62, 48, 122)
        d.rounded_rectangle([x, S * 0.86 - S * frac, x + bw, S * 0.86],
                            radius=bw / 2, fill=col + (255,))
    d.rectangle([0, S * 0.86, S, S], fill=DARK_SURFACE + (255,))
    # road dashes
    for i in range(3):
        x = S * 0.62 + i * S * 0.13
        d.rounded_rectangle([x, S * 0.925, x + S * 0.08, S * 0.945],
                            radius=S * 0.01, fill=MINT + (255,))

def cover_monsoon(d, ss):
    S = 600 * ss
    d.rectangle([0, 0, S, S], fill=(0, 0, 0, 255))  # rich black
    # coral sun
    d.ellipse([S * 0.10, S * 0.08, S * 0.42, S * 0.40], fill=CORAL + (255,))
    # rain: diagonal mint/violet strokes
    rng = np.random.default_rng(11)
    for i in range(70):
        x, y = rng.uniform(0, S), rng.uniform(0, S * 0.72)
        ln = rng.uniform(26, 54) * ss
        col = MINT if i % 3 else VIOLET
        d.line([x, y, x - ln * 0.35, y + ln], fill=col + (255,),
               width=max(1, int(5 * ss)))
    # layered flat hills
    d.ellipse([-S * 0.35, S * 0.62, S * 0.75, S * 1.25], fill=(10, 34, 30, 255))
    d.ellipse([S * 0.30, S * 0.70, S * 1.35, S * 1.35], fill=(8, 46, 38, 255))
    # puddle rings
    for cx, cy, r in [(0.74, 0.82, 0.10), (0.58, 0.92, 0.08), (0.88, 0.93, 0.07)]:
        d.ellipse([S * (cx - r), S * (cy - r * 0.32), S * (cx + r),
                   S * (cy + r * 0.32)], outline=MINT + (255,),
                  width=max(1, int(5 * ss)))

def cover_focus(d, ss):
    S = 600 * ss
    d.rectangle([0, 0, S, S], fill=(0, 0, 0, 255))  # rich black
    cx = cy = S * 0.5
    for frac, col in [(0.92, (26, 22, 44)), (0.74, VIOLET),
                      (0.58, (0, 0, 0)), (0.44, CORAL), (0.32, (0, 0, 0))]:
        r = S * frac / 2
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=col + (255,))
    # mint orbit dot
    ang = math.radians(-38)
    r = S * 0.37
    dx, dy = cx + r * math.cos(ang), cy + r * math.sin(ang)
    d.ellipse([dx - S * 0.035, dy - S * 0.035, dx + S * 0.035,
               dy + S * 0.035], fill=MINT + (255,))
    draw_mark(d, cx, cy, S * 0.30)

COVERS = {
    "midnight-drive": (cover_midnight, "Midnight Drive", LIGHT),
    "monsoon-morning": (cover_monsoon, "Monsoon Morning", LIGHT),
    "focus-flow": (cover_focus, "Focus Flow", LIGHT),
}

def make_cover(name):
    fn, title, text_col = COVERS[name]
    def draw(d, ss):
        fn(d, ss)
        d.text((36 * ss, 600 * ss - 64 * ss), title,
               font=font("black", 40 * ss), fill=text_col + (255,), anchor="la")
        d.text((38 * ss, 600 * ss - 108 * ss), "SONARA DEMO",
               font=font("bold", 19 * ss),
               fill=CORAL + (255,),
               anchor="la")
    return supersampled(600, 600, draw, ss=2)

# ---------------------------------------------------------------- Android
def capsule_path(cx, cy, w, h):
    r = w / 2
    return (f"M{cx - r:.2f},{cy - h / 2 + r:.2f} "
            f"a{r:.2f},{r:.2f} 0 0 1 {w:.2f},0 "
            f"v{h - w:.2f} a{r:.2f},{r:.2f} 0 0 1 {-w:.2f},0 Z")

def android_icons():
    # Adaptive icon: 108dp canvas, mark inside the 66dp safe zone
    # (disc diameter 62dp, centred).
    disc_d = 62.0
    s = disc_d / DISC_D
    cx = cy = 54.0
    r = disc_d / 2
    paths = [f'    <path android:fillColor="{hx(DARK_SURFACE)}" '
             f'android:pathData="M{cx - r:.2f},{cy:.2f} '
             f'a{r:.2f},{r:.2f} 0 1 0 {disc_d:.2f},0 '
             f'a{r:.2f},{r:.2f} 0 1 0 {-disc_d:.2f},0 Z"/>']
    x = cx - BARS_TOTAL_W * s / 2 + BAR_W * s / 2
    for h, col in zip(BAR_HEIGHTS, BAR_COLORS):
        paths.append(f'    <path android:fillColor="{hx(col)}" '
                     f'android:pathData="{capsule_path(x, cy, BAR_W * s, h * s)}"/>')
        x += (BAR_W + BAR_GAP) * s
    foreground = f'''<?xml version="1.0" encoding="utf-8"?>
<!-- Sonara adaptive icon foreground: play-triangle sound bars in a disc,
     kept inside the 66dp safe zone of the 108dp canvas. -->
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp"
    android:height="108dp"
    android:viewportWidth="108"
    android:viewportHeight="108">
{chr(10).join(paths)}
</vector>
'''
    (RES / "drawable").mkdir(parents=True, exist_ok=True)
    (RES / "drawable" / "ic_launcher_foreground.xml").write_text(foreground)
    print("wrote android/.../drawable/ic_launcher_foreground.xml")

    anydpi = RES / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@drawable/ic_launcher_foreground" />
</adaptive-icon>
''')
    print("wrote android/.../mipmap-anydpi-v26/ic_launcher.xml")

    (RES / "values").mkdir(parents=True, exist_ok=True)
    (RES / "values" / "ic_launcher_background.xml").write_text('''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#000000</color>
</resources>
''')
    print("wrote android/.../values/ic_launcher_background.xml")

    for folder, size in [("mipmap-mdpi", 48), ("mipmap-hdpi", 72),
                         ("mipmap-xhdpi", 96), ("mipmap-xxhdpi", 144),
                         ("mipmap-xxxhdpi", 192)]:
        save(icon_image(size), RES / folder / "ic_launcher.png")

# ---------------------------------------------------------------- audio
SR = 44100

def midi_freq(m):
    return 440.0 * 2 ** ((m - 69) / 12)

class Track:
    def __init__(self, seconds):
        self.buf = np.zeros((int(seconds * SR), 2), dtype=np.float64)
        self.seconds = seconds

    def add(self, start, samples, pan=0.0):
        i0 = int(start * SR)
        i1 = min(len(self.buf), i0 + len(samples))
        if i1 <= i0:
            return
        seg = samples[:i1 - i0]
        left = math.cos((pan + 1) * math.pi / 4)
        right = math.sin((pan + 1) * math.pi / 4)
        self.buf[i0:i1, 0] += seg * left
        self.buf[i0:i1, 1] += seg * right

    def tone(self, start, dur, midi, amp=0.2, kind="sine", pan=0.0,
             attack=0.01, release=0.15, decay=None):
        n = int(dur * SR)
        t = np.arange(n) / SR
        f = midi_freq(midi)
        if kind == "sine":
            wave_ = np.sin(2 * np.pi * f * t)
        elif kind == "triangle":
            wave_ = 2 * np.abs(2 * ((f * t) % 1) - 1) - 1
        elif kind == "pad":  # detuned sines + soft octave
            wave_ = (np.sin(2 * np.pi * f * t)
                     + 0.6 * np.sin(2 * np.pi * f * 1.003 * t)
                     + 0.6 * np.sin(2 * np.pi * f * 0.997 * t)
                     + 0.25 * np.sin(2 * np.pi * f * 2 * t)) / 2.45
        elif kind == "pluck":
            wave_ = (np.sin(2 * np.pi * f * t)
                     + 0.45 * np.sin(2 * np.pi * f * 2 * t)
                     + 0.18 * np.sin(2 * np.pi * f * 3 * t)) / 1.63
        else:
            raise ValueError(kind)
        env = np.ones(n)
        a = max(1, int(attack * SR))
        env[:a] = np.linspace(0, 1, a) ** 2
        r = max(1, int(release * SR))
        if r < n:
            env[-r:] *= np.linspace(1, 0, r) ** 2
        if decay is not None:
            env *= np.exp(-t / decay)
        self.add(start, wave_ * env * amp, pan)

    def kick(self, start, amp=0.5):
        n = int(0.28 * SR)
        t = np.arange(n) / SR
        f = 55 + 85 * np.exp(-t * 28)
        phase = 2 * np.pi * np.cumsum(f) / SR
        self.add(start, np.sin(phase) * np.exp(-t * 11) * amp)

    def hat(self, start, amp=0.05, rng=None, dur=0.05):
        n = int(dur * SR)
        noise = (rng or np.random.default_rng(1)).standard_normal(n + 1)
        hp = np.diff(noise)  # crude high-pass
        t = np.arange(n) / SR
        self.add(start, hp * np.exp(-t * 90) * amp)

    def finish(self, fade_in=0.4, fade_out=2.0, echo=0.0, echo_delay=0.375):
        x = self.buf
        if echo > 0:  # simple dotted echo for space
            d = int(echo_delay * SR)
            for k in (1, 2, 3):
                x[k * d:] += x[:-k * d] * (echo ** k)
        x = np.tanh(x * 1.1)  # soft clip
        peak = np.max(np.abs(x)) or 1.0
        x *= 0.89 / peak
        fi, fo = int(fade_in * SR), int(fade_out * SR)
        x[:fi] *= np.linspace(0, 1, fi)[:, None] ** 2
        x[-fo:] *= np.linspace(1, 0, fo)[:, None] ** 2
        return (x * 32767).astype(np.int16)

def write_wav(path, pcm):
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())

# Chord voicings as MIDI notes (original progressions/patterns).
def midnight_drive():
    bpm, bars = 84, 20
    beat, bar = 60 / bpm, 4 * 60 / bpm
    tr = Track(bars * bar + 1.0)
    rng = np.random.default_rng(42)
    chords = [  # Am7, Fmaj7, Cmaj7, G6  (pad voicing, bass root)
        ([57, 60, 64, 67], 33), ([53, 57, 60, 64], 29),
        ([48, 55, 59, 64], 36), ([55, 59, 62, 64], 31)]
    arp_steps = [0, 2, 1, 3, 2, 0, 3, 1]
    for b in range(bars):
        notes, bass = chords[b % 4]
        t0 = b * bar
        for i, m in enumerate(notes):
            tr.tone(t0, bar + 0.4, m, amp=0.075, kind="pad",
                    pan=-0.3 + 0.2 * i, attack=0.6, release=0.8)
        for e in range(8):  # soft eighth-note bass, root/fifth
            m = bass + (7 if e in (3, 6) else 0) + 12
            tr.tone(t0 + e * beat / 2, beat / 2, m, amp=0.16, kind="sine",
                    attack=0.008, release=0.08, decay=0.32)
        for e, step in enumerate(arp_steps):  # gentle arpeggio, octave up
            tr.tone(t0 + e * beat / 2, beat * 0.9, notes[step] + 12,
                    amp=0.085, kind="triangle",
                    pan=0.35 if e % 2 else -0.35, attack=0.005,
                    release=0.12, decay=0.42)
        if b >= 2:  # light pulse once the intro settles
            for beat_i in (0, 2):
                tr.kick(t0 + beat_i * beat, amp=0.34)
            for e in range(8):
                tr.hat(t0 + e * beat / 2, amp=0.028 if e % 2 else 0.015,
                       rng=rng)
    return tr.finish(echo=0.16, echo_delay=beat * 0.75)

def monsoon_morning():
    bpm, bars = 92, 20
    beat, bar = 60 / bpm, 4 * 60 / bpm
    tr = Track(bars * bar + 1.0)
    rng = np.random.default_rng(23)
    chords = [  # D, Bm7, G, A  (pad voicing, bass root)
        ([62, 66, 69], 38), ([59, 62, 66, 69], 35),
        ([55, 59, 62, 66], 43), ([57, 61, 64, 67], 33)]
    melody = [  # original pluck line, one bar of eighth notes per chord
        [74, None, 71, 69, 66, None, 69, 71],
        [74, None, 71, 66, 62, None, 66, 69],
        [71, None, 74, 71, 67, None, 71, 74],
        [73, None, 69, 64, 69, None, 73, 76]]
    for b in range(bars):
        notes, bass = chords[b % 4]
        t0 = b * bar
        for i, m in enumerate(notes):
            tr.tone(t0, bar + 0.3, m, amp=0.05, kind="pad",
                    pan=-0.25 + 0.18 * i, attack=0.5, release=0.7)
        tr.tone(t0, bar * 0.95, bass + 12, amp=0.15, kind="sine",
                attack=0.01, release=0.2, decay=1.1)
        tr.tone(t0 + 2 * beat, beat * 1.8, bass + 19, amp=0.09, kind="sine",
                attack=0.01, release=0.2, decay=0.8)
        for e, m in enumerate(melody[b % 4]):
            if m is not None:
                tr.tone(t0 + e * beat / 2, beat * 1.4, m, amp=0.16,
                        kind="pluck", pan=0.25 if e % 2 else -0.25,
                        attack=0.003, release=0.1, decay=0.55)
        # soft rain-like shaker ticks
        for e in range(16):
            tr.hat(t0 + e * beat / 4, amp=0.010 + 0.006 * (e % 4 == 2),
                   rng=rng, dur=0.035)
    return tr.finish(echo=0.20, echo_delay=beat * 0.75)

def focus_flow():
    bpm, bars = 60, 14
    beat, bar = 60 / bpm, 4 * 60 / bpm
    tr = Track(bars * bar + 2.0)
    chords = [  # Cmaj7, Am7, Fmaj7, G6 with slow top-note movement
        [48, 55, 59, 64], [45, 52, 55, 60],
        [41, 48, 52, 57], [43, 50, 55, 59]]
    top = [72, 69, 65, 67, 71, 69, 65, 62, 64, 69, 65, 67, 71, 72]
    for b in range(bars):
        notes = chords[b % 4]
        t0 = b * bar
        for i, m in enumerate(notes):
            tr.tone(t0, bar + 1.2, m + 12, amp=0.085, kind="pad",
                    pan=-0.4 + 0.27 * i, attack=1.6, release=1.8)
        tr.tone(t0, bar + 1.0, notes[0], amp=0.13, kind="sine",
                attack=0.8, release=1.4)
        tr.tone(t0 + beat, bar * 0.8, top[b], amp=0.075, kind="sine",
                pan=0.15, attack=0.9, release=1.6)
        tr.tone(t0 + beat, bar * 0.8, top[b] + 12, amp=0.018, kind="sine",
                pan=0.15, attack=1.1, release=1.6)
    return tr.finish(fade_in=1.2, fade_out=3.0, echo=0.12, echo_delay=1.5)

TRACKS = [
    ("midnight-drive", "Midnight Drive (Demo)", midnight_drive),
    ("monsoon-morning", "Monsoon Morning (Demo)", monsoon_morning),
    ("focus-flow", "Focus Flow (Demo)", focus_flow),
]

# Original lyrics written for these demo tracks (instrumental demos; the
# words ship as synced .lrc files and embedded MP3 lyrics so the lyrics
# view has something real to show). Free to redistribute with the app.
LYRICS = {
    "midnight-drive": [
        "City lights are drifting past the glass",
        "Every mile is softer than the last",
        "Neon rivers running through the dark",
        "I keep your name beside my beating heart",
        "Half the world is sleeping, we are wide awake",
        "Chasing quiet roads for quiet's sake",
        "Let the engine hum a lullaby",
        "Underneath a violet midnight sky",
        "If the morning finds us far from home",
        "We will still be singing as we roam",
    ],
    "monsoon-morning": [
        "Rain is tapping softly on the tin roof",
        "Morning light is silver, calm and new",
        "Steam is curling from a cup of tea",
        "And the whole wet world is breathing free",
        "Puddles hold the sky in little rings",
        "Every drop remembers gentle things",
        "Let the clouds go wandering where they may",
        "We have nowhere else to be today",
        "When the sun returns through thinning grey",
        "All the leaves will shine and we will stay",
    ],
    "focus-flow": [
        "Breathe in slow and let the noise dissolve",
        "One clear thought is all you need to hold",
        "Pages turning in a quiet room",
        "Ideas opening like flowers in bloom",
        "Nothing hurries, nothing pulls away",
        "Steady as the light at break of day",
        "Keep your mind a river, smooth and deep",
        "Promises you make are yours to keep",
        "Step by gentle step the work gets done",
        "Flow until the task and you are one",
    ],
}

def lrc_timestamp(seconds):
    minutes = int(seconds // 60)
    rest = seconds - minutes * 60
    return f"[{minutes:02d}:{rest:05.2f}]"

def write_lrc(name, title, duration):
    """Synced lyrics: lines spread evenly across the track, first line at
    4s and last line ending 5s before the track does."""
    lines = LYRICS[name]
    start, end = 4.0, duration - 5.0
    step = (end - start) / (len(lines) - 1)
    body = [f"[ti:{title}]", "[ar:Sonara Demo]", "[al:Sonara Demo Tracks]",
            "[by:Sonara]"]
    body += [f"{lrc_timestamp(start + i * step)}{line}"
             for i, line in enumerate(lines)]
    path = DEMO / f"{name}.lrc"
    path.write_text("\n".join(body) + "\n", encoding="utf-8")
    print("wrote", path.relative_to(PROJECT), path.stat().st_size, "bytes")

def make_tracks():
    ffmpeg = "/usr/bin/ffmpeg" if os.path.exists("/usr/bin/ffmpeg") else "ffmpeg"
    with tempfile.TemporaryDirectory() as tmp:
        for name, title, fn in TRACKS:
            wav_path = Path(tmp) / f"{name}.wav"
            pcm = fn()
            write_wav(wav_path, pcm)
            write_lrc(name, title, len(pcm) / SR)
            out = DEMO / f"{name}.mp3"
            cmd = [ffmpeg, "-y", "-v", "error", "-i", str(wav_path),
                   "-i", str(DEMO / f"{name}.png"),
                   "-map", "0:a", "-map", "1:v", "-c:a", "libmp3lame",
                   "-b:a", "96k", "-ar", str(SR), "-c:v", "mjpeg",
                   "-disposition:v", "attached_pic",
                   "-metadata", f"title={title}",
                   "-metadata", "artist=Sonara Demo",
                   "-metadata", "album=Sonara Demo Tracks",
                   "-metadata", "lyrics=" + "\n".join(LYRICS[name]),
                   "-metadata", "comment=Original synthesized demo track "
                                "with original lyrics, created for Sonara; "
                                "free to redistribute with the app.",
                   str(out)]
            subprocess.run(cmd, check=True)
            print("wrote", out.relative_to(PROJECT), out.stat().st_size, "bytes")

# ---------------------------------------------------------------- main
def main():
    BRAND.mkdir(parents=True, exist_ok=True)
    DEMO.mkdir(parents=True, exist_ok=True)
    logo_svg()
    save(icon_image(512), BRAND / "logo-512.png")
    save(banner(1280, 420, logo_d=252, title_size=96, tag_size=30,
                chip_h=48, chip_text=24), BRAND / "banner.png")
    save(banner(1280, 640, logo_d=344, title_size=128, tag_size=37,
                chip_h=56, chip_text=26), BRAND / "social-preview.png")
    android_icons()
    save(icon_image(64), WEB / "favicon.png")
    save(icon_image(192, rounded=False), WEB / "icons" / "Icon-192.png")
    save(icon_image(512, rounded=False), WEB / "icons" / "Icon-512.png")
    # Maskable: full-bleed ink, mark inside the central 80% safe circle.
    save(icon_image(192, disc_frac=0.76, rounded=False),
         WEB / "icons" / "Icon-maskable-192.png")
    save(icon_image(512, disc_frac=0.76, rounded=False),
         WEB / "icons" / "Icon-maskable-512.png")
    for name in COVERS:
        save(make_cover(name), DEMO / f"{name}.png")
    make_tracks()

if __name__ == "__main__":
    sys.exit(main())

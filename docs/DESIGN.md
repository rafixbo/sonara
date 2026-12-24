# Sonara design and motion system

UI is the top priority: every screen is screenshot-judged, and no
screen ships looking like a default template.

## Dark black identity

- Base `#000000` (true black, AMOLED pixels off) — the flagship and
  default theme. Dark (`#101014` surfaces), light and system themes
  exist as options; black is the identity.
- Surfaces `#101014` / `#17171F` with subtle elevation, never a
  grey-washed dark mode.
- Accents pop on black: violet `#8B6CFF` default, coral `#FF6B6B`,
  mint, sky, amber, pink. Flat colour only, no gradients anywhere.
- White text, contrast 4.5:1 or better, touch targets 48dp, SVG/
  Material icons only — never emoji as UI icons.
- Player artwork drives a cheap solid-colour ambient glow (shadow,
  not recomputed blur) so beauty does not cost battery.

## Motion tokens

| Token | Duration | Use |
|---|---|---|
| micro | 180ms | icon morphs, chips, small state changes |
| standard | 320ms | tab switches, list entrances, sheets |
| emphasized | 480ms | player open, lyrics glide, hero artwork |
| hero | 520ms | shared-element artwork morph |

Curves: easeOutCubic for entrances, an emphasized cubic for large
moves, easeOutBack sparingly for playful pops. Every transition is
intentional; there are no abrupt screen cuts.

## Signature transitions

- Mini-player artwork morphs into the full player (hero), with
  fade/slide page motion; swipe the mini-player horizontally for
  next/previous without dismissing it.
- Animated bottom navigation with Material 3 indicator; tab content
  cross-fades with a slight slide.
- Play/pause icon morphs; buffering shows a ring around the button.
- Staggered list entrances, reorderable queue with swipe-to-dismiss,
  spring bottom sheets and dialogs.
- Synced lyrics: active line grows, brightens and glides to centre;
  user scroll pauses auto-scroll and resumes after a pause.
- Skeleton shimmer on solid blocks (cheap opacity animation),
  haptic feedback on key actions, edge-to-edge system bars.

## Performance rules

Lazy lists with stable keys, capped artwork decode sizes, position
stream scoped to the seek bar and lyrics (never whole-app rebuilds),
no continuous blur, minimal animation when it cannot be seen. Target:
smooth 60/120fps scrolling on low-end phones.

## v1.1 redesign (2026-12-24)

After real-device feedback that every screen looked bad, the UI was
redesigned as Material 3 structure with Microsoft Fluent-style
glass: translucent layers, hairline borders and a top highlight
over a solid true-black base. Rules that keep it smooth and
battery-friendly on budget phones:

- Backdrop blur only on small docked surfaces (mini-player,
  floating navigation pill, shelf play pills, sheets). Never
  full-screen, never in scrolling lists.
- Ambient colour is a static radial gradient, cross-faded only on
  track change. No continuously recomputed blur.
- Plus Jakarta Sans (OFL, bundled) with a real type scale;
  secondary text is neutral grey, surfaces are neutral (no violet
  wash), accent is spent on small identity moments only.
- Motion is fast and YouTube-like: 150/240/380 ms tokens, tabs
  keep state and scroll position, list entrances run once for the
  first screen only and never replay while scrolling.
- Lyrics: white active line, dimmed neighbours, fade mask, scale
  animation instead of font-size reflow.

# Contributing to Sonara

Thanks for helping. Sonara is an online MP3 player with synced lyrics:
legal sources only, audio only, UI first, battery always in mind.

## Ground rules

- No YouTube fetching/extraction/embedding, no video features, no
  copyrighted music or assets. New online sources must be legal,
  keyless (no embedded secrets) and verified live before proposal.
- English only in code, comments, UI strings, docs and commits.
- Original code and design. Existing players are inspiration for UX
  patterns only; do not copy code, assets or text.
- Battery: no background polling, no trackers, cache aggressively,
  keep animations cheap and intentional.
- Every screen must look deliberate in the true-black theme.

## Development

```sh
flutter pub get
flutter analyze
flutter test
flutter run
```

Add tests for core logic changes (queue, lyrics, parsing, library).
Keep pull requests focused, describe the user-visible change, and
note anything unproven on a real device.

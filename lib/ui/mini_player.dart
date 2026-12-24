/// Mini-player bar: artwork Hero-morphs into the full player,
/// swipe sideways for next/previous, swipe down to stop, thin
/// progress line, animated play/pause.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app_scope.dart';
import 'player_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class MiniPlayer extends StatelessWidget {
  const MiniPlayer({super.key, required this.scope});

  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: scope.player,
      builder: (context, _) {
        final track = scope.player.current;
        final scheme = Theme.of(context).colorScheme;
        return AnimatedSwitcher(
          duration: Motion.emphasized,
          switchInCurve: Motion.emphasizedCurve,
          switchOutCurve: Motion.easeOut,
          transitionBuilder: (child, animation) => SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(animation),
            child: FadeTransition(opacity: animation, child: child),
          ),
          child: track == null
              ? const SizedBox.shrink(key: ValueKey('mini-empty'))
              : Padding(
                  key: const ValueKey('mini-player'),
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  child: Dismissible(
                    key: ValueKey('mini-dismiss-${track.id}'),
                    direction: DismissDirection.horizontal,
                    confirmDismiss: (direction) async {
                      HapticFeedback.lightImpact();
                      if (direction == DismissDirection.endToStart) {
                        await scope.player.skipNext();
                      } else {
                        await scope.player.skipPrevious();
                      }
                      return false;
                    },
                    child: GlassSurface(
                      radius: 24,
                      blur: false,
                      tint: scheme.surfaceContainerHigh.withValues(alpha: 0.72),
                      child: Material(
                        color: Colors.transparent,
                        elevation: 0,
                        borderRadius: BorderRadius.circular(24),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: () {
                            Navigator.of(context).push(
                              PageRouteBuilder<void>(
                                transitionDuration: Motion.hero,
                                reverseTransitionDuration: Motion.standard,
                                pageBuilder: (_, _, _) =>
                                    PlayerScreen(scope: scope),
                                transitionsBuilder: (_, animation, _, child) {
                                  return FadeTransition(
                                    opacity: CurvedAnimation(
                                      parent: animation,
                                      curve: Motion.easeOut,
                                    ),
                                    child: SlideTransition(
                                      position:
                                          Tween<Offset>(
                                            begin: const Offset(0, 0.06),
                                            end: Offset.zero,
                                          ).animate(
                                            CurvedAnimation(
                                              parent: animation,
                                              curve: Motion.emphasizedCurve,
                                            ),
                                          ),
                                      child: child,
                                    ),
                                  );
                                },
                              ),
                            );
                          },
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(10, 9, 6, 9),
                                child: Row(
                                  children: [
                                    Artwork(
                                      track: track,
                                      size: 50,
                                      radius: 12,
                                      heroTag: 'now-playing-artwork',
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            track.title,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: scheme.onSurface,
                                            ),
                                          ),
                                          Text(
                                            track.artist,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: scheme.onSurfaceVariant,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Lyrics',
                                      icon: const Icon(Icons.lyrics_rounded),
                                      onPressed: () {
                                        Navigator.of(context).push(
                                          MaterialPageRoute<void>(
                                            builder: (_) => PlayerScreen(
                                              scope: scope,
                                              showLyrics: true,
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    PlayPauseButton(
                                      playing: scope.player.playing,
                                      size: 48,
                                      onPressed: scope.player.togglePlay,
                                    ),
                                    IconButton(
                                      tooltip: 'Next',
                                      icon: const Icon(
                                        Icons.skip_next_rounded,
                                        size: 30,
                                      ),
                                      onPressed: scope.player.skipNext,
                                    ),
                                  ],
                                ),
                              ),
                              _MiniProgress(scope: scope),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _MiniProgress extends StatelessWidget {
  const _MiniProgress({required this.scope});

  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (scope.player.isLive) return const SizedBox(height: 3);
    return StreamBuilder<Duration>(
      stream: scope.player.player.positionStream,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        final duration = scope.player.player.duration ?? Duration.zero;
        final fraction = duration.inMilliseconds <= 0
            ? 0.0
            : (position.inMilliseconds / duration.inMilliseconds).clamp(
                0.0,
                1.0,
              );
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(20),
          ),
          child: LinearProgressIndicator(
            value: fraction,
            minHeight: 3,
            backgroundColor: scheme.surfaceContainerHighest,
            valueColor: AlwaysStoppedAnimation<Color>(scheme.primary),
          ),
        );
      },
    );
  }
}

/// Full player: hero artwork morph from the mini-player, ambient
/// artwork glow (cheap solid colour, no blur recomputation),
/// animated controls, seek bar, queue sheet and lyrics toggle.
library;

import 'package:flutter/material.dart' hide RepeatMode;
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

import '../core/format.dart';
import '../core/queue.dart';
import 'app_scope.dart';
import 'lyrics_view.dart';
import 'theme.dart';
import 'widgets.dart';

class PlayerScreen extends StatefulWidget {
  const PlayerScreen({super.key, required this.scope, this.showLyrics = false});

  final bool showLyrics;

  final AppScope scope;

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late bool _showLyrics = widget.showLyrics;

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final scheme = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: scope.player,
      builder: (context, _) {
        final track = scope.player.current;
        if (track == null) {
          return const Scaffold(
            body: EmptyState(
              icon: Icons.music_off_rounded,
              title: 'Nothing playing',
              message: 'Pick a track and it will appear here.',
            ),
          );
        }
        final glow = Color.lerp(
          artworkColor(track.title, scheme.brightness),
          scheme.primary,
          0.55,
        )!;
        return Scaffold(
          body: Stack(
            children: [
              // Ambient wash: static radial gradient, no blur
              // passes and no hard disc edge.
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AnimatedSwitcher(
                  duration: Motion.emphasized,
                  child: AmbientGlow(
                    key: ValueKey(track.id),
                    color: glow,
                    height: 460,
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: 'Close player',
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 30,
                            ),
                            onPressed: () => Navigator.pop(context),
                          ),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'NOW PLAYING',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 2.2,
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  track.source.label,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: scheme.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: 'More actions',
                            icon: const Icon(Icons.more_vert_rounded),
                            onPressed: () =>
                                scope.showTrackActions(context, track),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: Motion.emphasized,
                        switchInCurve: Motion.emphasizedCurve,
                        switchOutCurve: Motion.easeOut,
                        transitionBuilder: (child, animation) => FadeTransition(
                          opacity: animation,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.045),
                              end: Offset.zero,
                            ).animate(animation),
                            child: child,
                          ),
                        ),
                        child: _showLyrics
                            ? LyricsBody(
                                key: ValueKey('lyrics-${track.id}'),
                                scope: scope,
                                track: track,
                              )
                            : _ArtworkAndTitle(
                                key: ValueKey('art-${track.id}'),
                                scope: scope,
                              ),
                      ),
                    ),
                    _SeekBar(scope: scope),
                    _Controls(scope: scope),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 20),
                      child: GlassSurface(
                        radius: 24,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _PlayerToolButton(
                              icon: _showLyrics
                                  ? Icons.album_rounded
                                  : Icons.lyrics_rounded,
                              label: _showLyrics ? 'Artwork' : 'Lyrics',
                              active: _showLyrics,
                              onTap: () =>
                                  setState(() => _showLyrics = !_showLyrics),
                            ),
                            _PlayerToolButton(
                              icon: Icons.queue_music_rounded,
                              label: 'Queue',
                              onTap: () => showQueueSheet(context, scope),
                            ),
                            _PlayerToolButton(
                              icon: Icons.bedtime_outlined,
                              label: scope.player.sleepTimerMinutes > 0
                                  ? '${scope.player.sleepTimerMinutes}m'
                                  : 'Sleep',
                              active: scope.player.sleepTimerMinutes > 0,
                              onTap: () => showSleepTimerSheet(context, scope),
                            ),
                            _PlayerToolButton(
                              icon: Icons.speed_rounded,
                              label:
                                  '${scope.player.player.speed.toStringAsFixed(2).replaceAll(RegExp(r'0$'), '')}x',
                              onTap: () => showSpeedSheet(context, scope),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ArtworkAndTitle extends StatelessWidget {
  const _ArtworkAndTitle({super.key, required this.scope});

  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    final track = scope.player.current!;
    final scheme = Theme.of(context).colorScheme;
    final size = MediaQuery.sizeOf(context);
    // Fit small screens (360x640 itel): artwork shrinks with
    // height instead of clipping title/heart off-screen.
    final artSize = (size.width - 64)
        .clamp(160.0, 380.0)
        .clamp(160.0, size.height * 0.34);
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 18, 32, 8),
        child: Column(
          children: [
            GestureDetector(
              onHorizontalDragEnd: (details) {
                final velocity = details.primaryVelocity ?? 0;
                if (velocity < -220) {
                  HapticFeedback.lightImpact();
                  scope.player.skipNext();
                } else if (velocity > 220) {
                  HapticFeedback.lightImpact();
                  scope.player.skipPrevious();
                }
              },
              child: AnimatedScale(
                scale: scope.player.playing ? 1.0 : 0.94,
                duration: Motion.emphasized,
                curve: Motion.emphasizedCurve,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.55),
                        blurRadius: 42,
                        offset: const Offset(0, 18),
                      ),
                    ],
                  ),
                  child: Artwork(
                    track: track,
                    size: artSize,
                    radius: 28,
                    heroTag: 'now-playing-artwork',
                  ),
                ),
              ),
            ),
            const SizedBox(height: 30),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 25,
                          height: 1.15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.5,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        track.subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                AnimatedBuilder(
                  animation: scope.store,
                  builder: (context, _) {
                    final favorite = scope.store.isFavorite(track.id);
                    return IconButton(
                      tooltip: favorite
                          ? 'Remove from favourites'
                          : 'Add to favourites',
                      iconSize: 30,
                      icon: AnimatedSwitcher(
                        duration: Motion.micro,
                        transitionBuilder: (child, animation) =>
                            ScaleTransition(scale: animation, child: child),
                        child: Icon(
                          favorite
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          key: ValueKey(favorite),
                          color: favorite
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        scope.store.toggleFavorite(track);
                      },
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SeekBar extends StatefulWidget {
  const _SeekBar({required this.scope});

  final AppScope scope;

  @override
  State<_SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<_SeekBar> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final scope = widget.scope;
    final player = scope.player.player;
    if (scope.player.isLive) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(28, 8, 28, 4),
        child: Row(
          children: [
            Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(
                color: scheme.error,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'LIVE',
              style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.6),
            ),
          ],
        ),
      );
    }
    return StreamBuilder<Duration>(
      stream: player.positionStream,
      builder: (context, snapshot) {
        final position = snapshot.data ?? Duration.zero;
        final duration = player.duration ?? Duration.zero;
        final max = duration.inMilliseconds.toDouble();
        final value = position.inMilliseconds.toDouble().clamp(
          0.0,
          max <= 0 ? 1.0 : max,
        );
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(
            children: [
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 5,
                  thumbShape: const RoundSliderThumbShape(
                    enabledThumbRadius: 8,
                  ),
                ),
                child: Slider(
                  value: max <= 0 ? 0 : (_dragValue ?? value),
                  max: max <= 0 ? 1 : max,
                  // Seek once on release: seeking on every drag tick
                  // storms the network with range requests.
                  onChanged: max <= 0
                      ? null
                      : (v) => setState(() => _dragValue = v),
                  onChangeEnd: max <= 0
                      ? null
                      : (v) {
                          setState(() => _dragValue = null);
                          scope.player.seek(Duration(milliseconds: v.round()));
                        },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      formatDuration(position),
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      '-${formatDuration(duration - position)}',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls({required this.scope});

  final AppScope scope;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final queue = scope.player.queue;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          IconButton(
            tooltip: 'Shuffle',
            iconSize: 26,
            color: queue.shuffle ? scheme.primary : scheme.onSurfaceVariant,
            icon: const Icon(Icons.shuffle_rounded),
            onPressed: () {
              HapticFeedback.selectionClick();
              scope.player.toggleShuffle();
            },
          ),
          IconButton(
            tooltip: 'Previous',
            iconSize: 42,
            icon: const Icon(Icons.skip_previous_rounded),
            onPressed: scope.player.skipPrevious,
          ),
          StreamBuilder<PlayerState>(
            stream: scope.player.player.playerStateStream,
            builder: (context, snapshot) {
              final processing = snapshot.data?.processingState;
              final buffering =
                  processing == ProcessingState.loading ||
                  processing == ProcessingState.buffering;
              return Stack(
                alignment: Alignment.center,
                children: [
                  PlayPauseButton(
                    playing: scope.player.playing,
                    size: 78,
                    filled: true,
                    onPressed: scope.player.togglePlay,
                  ),
                  if (buffering)
                    SizedBox(
                      width: 78,
                      height: 78,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: scheme.primary.withValues(alpha: 0.7),
                      ),
                    ),
                ],
              );
            },
          ),
          IconButton(
            tooltip: 'Next',
            iconSize: 42,
            icon: const Icon(Icons.skip_next_rounded),
            onPressed: scope.player.skipNext,
          ),
          IconButton(
            tooltip: 'Repeat',
            iconSize: 26,
            color: queue.repeat == RepeatMode.off
                ? scheme.onSurfaceVariant
                : scheme.primary,
            icon: Icon(
              queue.repeat == RepeatMode.one
                  ? Icons.repeat_one_rounded
                  : Icons.repeat_rounded,
            ),
            onPressed: () {
              HapticFeedback.selectionClick();
              scope.player.cycleRepeat();
            },
          ),
        ],
      ),
    );
  }
}

class _PlayerToolButton extends StatelessWidget {
  const _PlayerToolButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = active ? scheme.primary : scheme.onSurfaceVariant;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showQueueSheet(BuildContext context, AppScope scope) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (sheetContext) {
      return AnimatedBuilder(
        animation: scope.player,
        builder: (context, _) {
          final queue = scope.player.queue;
          return SafeArea(
            child: SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.72,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 4, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Queue (${queue.tracks.length})',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: queue.tracks.length > 1
                              ? scope.player.clearUpcoming
                              : null,
                          child: const Text('Clear upcoming'),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: queue.isEmpty
                        ? const EmptyState(
                            icon: Icons.queue_music_rounded,
                            title: 'Queue is empty',
                            message: 'Play something and it will line up here.',
                          )
                        : ReorderableListView.builder(
                            padding: const EdgeInsets.fromLTRB(10, 0, 10, 24),
                            itemCount: queue.tracks.length,
                            onReorder: scope.player.moveInQueue,
                            itemBuilder: (context, index) {
                              final track = queue.tracks[index];
                              return Dismissible(
                                key: ValueKey('queue-${track.id}-$index'),
                                direction: DismissDirection.endToStart,
                                background: Container(
                                  alignment: Alignment.centerRight,
                                  padding: const EdgeInsets.only(right: 22),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context).colorScheme.error
                                        .withValues(alpha: 0.18),
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Icon(
                                    Icons.delete_outline_rounded,
                                    color: Theme.of(context).colorScheme.error,
                                  ),
                                ),
                                onDismissed: (_) =>
                                    scope.player.removeFromQueue(index),
                                child: TrackTile(
                                  track: track,
                                  isCurrent: index == queue.index,
                                  isPlaying: scope.player.playing,
                                  onTap: () => scope.player.jumpTo(index),
                                  trailing: ReorderableDragStartListener(
                                    index: index,
                                    child: const Padding(
                                      padding: EdgeInsets.all(10),
                                      child: Icon(Icons.drag_handle_rounded),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

Future<void> showSleepTimerSheet(BuildContext context, AppScope scope) {
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sleep timer',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            Text(
              'Playback pauses when the timer ends. No background '
              'polling, so it costs no battery while you listen.',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final minutes in sleepTimerChoices)
                  ChoiceChip(
                    label: Text(sleepTimerLabel(minutes)),
                    selected: scope.player.sleepTimerMinutes == minutes,
                    onSelected: (_) {
                      scope.player.setSleepTimer(minutes);
                      Navigator.pop(sheetContext);
                      showSonaraSnack(
                        context,
                        minutes == 0
                            ? 'Sleep timer off'
                            : 'Sleep timer: $minutes minutes',
                      );
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showSpeedSheet(BuildContext context, AppScope scope) {
  const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];
  return showModalBottomSheet<void>(
    context: context,
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Playback speed',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final speed in speeds)
                  ChoiceChip(
                    label: Text('${speed}x'),
                    selected: (scope.player.player.speed - speed).abs() < 0.01,
                    onSelected: (_) async {
                      await scope.player.setSpeed(speed);
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

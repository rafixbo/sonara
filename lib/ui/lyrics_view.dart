/// Flagship lyrics surface: synced lines highlight and glide to
/// centre as the song plays, tap a line to seek there, plain lyrics
/// fallback, graceful no-lyrics state with paste-your-own.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/lyrics.dart';
import '../core/models.dart';
import 'app_scope.dart';
import 'theme.dart';
import 'track_actions.dart';
import 'widgets.dart';

class LyricsScreen extends StatelessWidget {
  const LyricsScreen({super.key, required this.scope, required this.track});

  final AppScope scope;
  final Track track;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              track.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 18),
            ),
            Text(
              track.artist,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: LyricsBody(scope: scope, track: track),
    );
  }
}

/// Lyrics body shared by the full screen and the player sheet.
class LyricsBody extends StatefulWidget {
  const LyricsBody({super.key, required this.scope, required this.track});

  final AppScope scope;
  final Track track;

  @override
  State<LyricsBody> createState() => _LyricsBodyState();
}

class _LyricsBodyState extends State<LyricsBody> {
  Lyrics? _lyrics;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(LyricsBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.track.id != widget.track.id) _load();
  }

  int _loadGeneration = 0;

  Future<void> _load() async {
    final generation = ++_loadGeneration;
    final trackId = widget.track.id;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final lyrics = await widget.scope.libraryService.lyricsFor(widget.track);
      if (!mounted ||
          generation != _loadGeneration ||
          widget.track.id != trackId) {
        return;
      }
      setState(() {
        _lyrics = lyrics;
        _loading = false;
      });
    } on LyricsException catch (error) {
      if (!mounted || generation != _loadGeneration) return;
      setState(() {
        _error = error.message;
        _loading = false;
      });
    }
  }

  Future<void> _pasteLyrics() async {
    final text = await promptText(
      context,
      title: 'Paste lyrics',
      hint: 'Plain lyrics or LRC with [mm:ss] timestamps',
      multiline: true,
    );
    if (text == null || text.trim().isEmpty) return;
    final lyrics = lyricsFromText(text, origin: 'pasted');
    await widget.scope.libraryService.saveLyrics(widget.track, lyrics);
    if (!mounted) return;
    setState(() => _lyrics = lyrics);
    showSonaraSnack(context, 'Lyrics saved on this device');
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Finding lyrics...'),
          ],
        ),
      );
    }
    if (_error != null) {
      return ErrorState(message: _error!, onRetry: _load);
    }
    final lyrics = _lyrics ?? const Lyrics();
    if (lyrics.isEmpty) {
      return EmptyState(
        icon: Icons.lyrics_outlined,
        title: 'No lyrics found',
        message:
            'LRCLIB has no match for this track yet. Paste lyrics once '
            'and Sonara keeps them on this device.',
        actionLabel: 'Paste lyrics',
        onAction: _pasteLyrics,
      );
    }
    if (lyrics.hasSynced) {
      return _SyncedLyrics(scope: widget.scope, lyrics: lyrics);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(26, 18, 26, 40),
      children: [
        _SourceBadge(source: lyrics.source),
        const SizedBox(height: 14),
        SelectableText(
          lyrics.plain,
          style: TextStyle(
            fontSize: 19,
            height: 1.65,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _SourceBadge extends StatelessWidget {
  const _SourceBadge({required this.source});

  final String source;

  @override
  Widget build(BuildContext context) {
    final label = switch (source) {
      'lrclib' => 'Lyrics from LRCLIB, cached on device',
      'embedded' => 'Embedded in the MP3 file',
      'sidecar' => 'From sidecar .lrc file',
      'demo' => 'Original demo lyrics',
      'pasted' => 'Saved by you on this device',
      _ => 'Lyrics',
    };
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Icon(Icons.lyrics_rounded, size: 16, color: scheme.primary),
        const SizedBox(width: 7),
        Text(
          label,
          style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _SyncedLyrics extends StatefulWidget {
  const _SyncedLyrics({required this.scope, required this.lyrics});

  final AppScope scope;
  final Lyrics lyrics;

  @override
  State<_SyncedLyrics> createState() => _SyncedLyricsState();
}

class _SyncedLyricsState extends State<_SyncedLyrics> {
  final ScrollController _scroll = ScrollController();
  final Map<int, GlobalKey> _keys = {};
  int _active = -1;
  StreamSubscription<Duration>? _subscription;
  bool _userScrolling = false;
  Timer? _resumeTimer;

  @override
  void initState() {
    super.initState();
    // Seed from current position so opening lyrics mid-song
    // (even paused) highlights the right line immediately.
    _active = widget.lyrics.activeIndexAt(widget.scope.player.player.position);
    _subscription = widget.scope.player.player.positionStream.listen((pos) {
      final index = widget.lyrics.activeIndexAt(pos);
      if (index != _active && mounted) {
        setState(() => _active = index);
        if (!_userScrolling) _scrollToActive();
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _resumeTimer?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToActive() {
    if (_active < 0) return;
    final key = _keys[_active];
    final context = key?.currentContext;
    if (context == null) return;
    Scrollable.ensureVisible(
      context,
      alignment: 0.42,
      duration: Motion.emphasized,
      curve: Motion.emphasizedCurve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification is ScrollStartNotification &&
            notification.dragDetails != null) {
          _userScrolling = true;
          _resumeTimer?.cancel();
        }
        if (notification is ScrollEndNotification) {
          _resumeTimer = Timer(const Duration(seconds: 4), () {
            _userScrolling = false;
            _scrollToActive();
          });
        }
        return false;
      },
      child: ShaderMask(
        shaderCallback: (rect) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.transparent,
            Colors.black,
            Colors.black,
            Colors.transparent,
          ],
          stops: [0.0, 0.08, 0.9, 1.0],
        ).createShader(rect),
        blendMode: BlendMode.dstIn,
        child: ListView.builder(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(26, 30, 26, 120),
          itemCount: widget.lyrics.synced.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: _SourceBadge(source: widget.lyrics.source),
              );
            }
            final lineIndex = index - 1;
            final line = widget.lyrics.synced[lineIndex];
            final isActive = lineIndex == _active;
            final distance = (_active - lineIndex).abs();
            final opacity = isActive
                ? 1.0
                : distance == 1
                ? 0.52
                : 0.45;
            _keys.putIfAbsent(lineIndex, () => GlobalKey());
            return InkWell(
              key: _keys[lineIndex],
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                HapticFeedback.selectionClick();
                widget.scope.player.seek(line.time);
                if (!widget.scope.player.playing) {
                  widget.scope.player.play();
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: AnimatedScale(
                  scale: isActive ? 1.0 : 0.92,
                  alignment: Alignment.centerLeft,
                  duration: Motion.standard,
                  curve: Motion.emphasizedCurve,
                  child: AnimatedDefaultTextStyle(
                    duration: Motion.standard,
                    curve: Motion.easeOut,
                    style: TextStyle(
                      fontSize: 26,
                      height: 1.3,
                      fontWeight: isActive ? FontWeight.w900 : FontWeight.w700,
                      letterSpacing: -0.4,
                      color: scheme.onSurface.withValues(alpha: opacity),
                    ),
                    child: Text(line.text.isEmpty ? '♪' : line.text),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

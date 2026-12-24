/// Playback engine: just_audio for decoding, audio_service for
/// background playback and the Android media notification.
///
/// Battery discipline: the player holds no wakelock of its own while
/// paused (audio_service only keeps the foreground service alive
/// during playback), there are no polling timers except an optional
/// sleep timer, and artwork/metadata are cached by the UI layer.
library;

import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../core/models.dart';
import '../core/online.dart';
import '../core/queue.dart';

/// Equalizer presets as band gains in decibels, applied across
/// however many bands the device exposes (interpolated).
const Map<String, List<double>> equalizerPresets = {
  'Flat': [0, 0, 0, 0, 0],
  'Bass': [6, 4, 1, 0, 0],
  'Treble': [0, 0, 1, 4, 6],
  'Vocal': [-2, 1, 5, 3, -1],
  'Rock': [5, 3, -1, 3, 5],
  'Jazz': [4, 2, 0, 2, 4],
  'Classical': [4, 2, -1, 2, 3],
  'Loudness': [5, 3, 0, 3, 5],
};

/// Interpolates a 5-point preset onto [bandCount] device bands.
List<double> presetGainsForBands(String preset, int bandCount) {
  final points = equalizerPresets[preset] ?? equalizerPresets['Flat']!;
  if (bandCount <= 0) return const [];
  if (bandCount == 1) return [points[2]];
  return List.generate(bandCount, (i) {
    final position = i / (bandCount - 1) * (points.length - 1);
    final lower = position.floor();
    final upper = position.ceil();
    if (lower == upper) return points[lower];
    final fraction = position - lower;
    return points[lower] * (1 - fraction) + points[upper] * fraction;
  });
}

class SonaraAudioHandler extends BaseAudioHandler
    with QueueHandler, SeekHandler {
  SonaraAudioHandler(this._controller) {
    _controller.player.playbackEventStream.listen(
      _broadcastState,
      // Errors are handled (retry/skip) by the controller; this
      // listener only mirrors state for the notification.
      onError: (Object _) {},
    );
    _controller.player.currentIndexStream.listen((index) {
      if (index != null && index < _controller.queue.tracks.length) {
        mediaItem.add(
          _controller.mediaItemFor(_controller.queue.tracks[index]),
        );
      }
    });
  }

  final PlayerController _controller;

  void _broadcastState(PlaybackEvent event) {
    final player = _controller.player;
    playbackState.add(
      playbackState.value.copyWith(
        controls: [
          MediaControl.skipToPrevious,
          if (player.playing) MediaControl.pause else MediaControl.play,
          MediaControl.skipToNext,
          MediaControl.stop,
        ],
        systemActions: const {
          MediaAction.seek,
          MediaAction.seekForward,
          MediaAction.seekBackward,
        },
        androidCompactActionIndices: const [0, 1, 2],
        processingState: switch (player.processingState) {
          ProcessingState.idle => AudioProcessingState.idle,
          ProcessingState.loading => AudioProcessingState.loading,
          ProcessingState.buffering => AudioProcessingState.buffering,
          ProcessingState.ready => AudioProcessingState.ready,
          ProcessingState.completed => AudioProcessingState.completed,
        },
        playing: player.playing,
        updatePosition: player.position,
        bufferedPosition: player.bufferedPosition,
        speed: player.speed,
        queueIndex: event.currentIndex,
      ),
    );
  }

  @override
  Future<void> play() => _controller.play();

  @override
  Future<void> pause() => _controller.pause();

  @override
  Future<void> stop() => _controller.stop();

  @override
  Future<void> seek(Duration position) => _controller.seek(position);

  @override
  Future<void> skipToNext() => _controller.skipNext();

  @override
  Future<void> skipToPrevious() => _controller.skipPrevious();

  @override
  Future<void> skipToQueueItem(int index) => _controller.jumpTo(index);
}

class PlayerController extends ChangeNotifier {
  PlayerController({void Function(Track track)? onTrackPlayed})
    : _onTrackPlayed = onTrackPlayed {
    _equalizer = AndroidEqualizer();
    player = AudioPlayer(
      audioPipeline: _supportsEqualizer
          ? AudioPipeline(androidAudioEffects: [_equalizer])
          : null,
      // Slow-mobile tuning: start after ~0.8s buffered instead of
      // the ~2.5s default (first sound sooner on BD mobile data),
      // rebuffer after ~1.5s, but keep a deep max buffer to ride
      // out dips. Measured 2026-12-24: Audius streams are 320kbps
      // with ~3.6s median time-to-first-byte, so start threshold
      // dominates perceived "does not play".
      audioLoadConfiguration: const AudioLoadConfiguration(
        androidLoadControl: AndroidLoadControl(
          minBufferDuration: Duration(seconds: 15),
          maxBufferDuration: Duration(seconds: 120),
          bufferForPlaybackDuration: Duration(milliseconds: 800),
          bufferForPlaybackAfterRebufferDuration: Duration(milliseconds: 1500),
          backBufferDuration: Duration(seconds: 30),
        ),
        darwinLoadControl: DarwinLoadControl(
          automaticallyWaitsToMinimizeStalling: false,
          preferredForwardBufferDuration: Duration(seconds: 30),
        ),
      ),
    );
    _subscriptions.addAll([
      player.currentIndexStream.listen(_onIndexChanged),
      // Stream failures arrive here, not from setAudioSources.
      // Without this listener a dead stream stalled silently.
      player.playbackEventStream.listen((_) {}, onError: _onPlaybackError),
      player.processingStateStream.listen((state) {
        if (state == ProcessingState.completed) _onCompleted();
        if (state == ProcessingState.ready) {
          _cancelLoadWatchdog();
          // Only forgive the retry budget after real playback, not
          // on ready: a flaky stream that reaches ready then dies
          // must eventually skip, not retry forever.
          final id = current?.id;
          if (id != null) {
            Future<void>.delayed(const Duration(seconds: 30), () {
              if (current?.id == id && playing) {
                _retriedTrackIds.remove(id);
              }
            });
          }
        }
        if ((state == ProcessingState.buffering ||
                state == ProcessingState.loading) &&
            _wantsPlaying) {
          _armLoadWatchdog();
        }
        notifyListeners();
      }),
      player.playingStream.listen((_) => notifyListeners()),
      player.positionStream.listen((_) {
        // Position ticks are consumed via StreamBuilder in the UI;
        // notifying here would rebuild the whole app every tick.
      }),
    ]);
  }

  static bool get _supportsEqualizer =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  late final AudioPlayer player;
  late final AndroidEqualizer _equalizer;
  final void Function(Track track)? _onTrackPlayed;
  final List<StreamSubscription<Object?>> _subscriptions = [];

  QueueState queue = const QueueState();
  SonaraAudioHandler? handler;

  Timer? _sleepTimer;
  DateTime? sleepTimerEndsAt;
  int sleepTimerMinutes = 0;

  String? lastError;

  /// Bumped every time [lastError] is set, so the UI can show a
  /// message even when the text repeats.
  int errorTick = 0;
  bool equalizerEnabled = false;

  final Set<String> _retriedTrackIds = {};
  final Set<String> _failedTrackIds = {};
  Timer? _loadWatchdog;
  bool _recovering = false;
  bool _recoveryPending = false;

  /// The user's intent. Recovery/watchdog must never restart
  /// playback the user paused.
  bool _wantsPlaying = false;

  /// Bumped on every user-initiated load so a slow earlier tap
  /// cannot overwrite a later one.
  int _generation = 0;

  void _setError(String message) {
    lastError = message;
    errorTick++;
    notifyListeners();
  }

  Track? get current => queue.current;
  bool get playing => player.playing;
  bool get isLive => current?.isLive ?? false;

  MediaItem mediaItemFor(Track track) => MediaItem(
    id: track.id,
    title: track.title,
    artist: track.artist.isEmpty ? 'Sonara' : track.artist,
    album: track.album.isEmpty ? null : track.album,
    artUri: track.artworkUrl != null && track.artworkUrl!.startsWith('http')
        ? Uri.tryParse(track.artworkUrl!)
        : null,
    duration: track.durationMs != null
        ? Duration(milliseconds: track.durationMs!)
        : null,
    extras: {'source': track.source.name, 'live': track.isLive},
  );

  AudioSource _sourceFor(Track track) {
    final tag = mediaItemFor(track);
    switch (track.source) {
      case TrackSource.demo:
        return AudioSource.asset(track.uri, tag: tag);
      case TrackSource.local:
        return AudioSource.file(track.uri, tag: tag);
      case TrackSource.online:
        // playbackUrlFor re-resolves Audius tracks through the
        // fresh stream endpoint; the signed node URL saved by
        // older versions can point at a dead node. The caching
        // source keeps downloaded audio on device, so replays,
        // retries and seek-backs do not re-pay the redirect chain
        // or re-download on mobile data.
        // ignore: experimental_member_use
        return LockCachingAudioSource(
          Uri.parse(playbackUrlFor(track)),
          tag: tag,
          headers: const {'User-Agent': sonaraUserAgent},
        );
    }
  }

  Future<void> _loadQueue({
    required bool autoplay,
    Duration startPosition = Duration.zero,
  }) async {
    lastError = null;
    final generation = ++_generation;
    try {
      await player.setAudioSources(
        [for (final track in queue.tracks) _sourceFor(track)],
        initialIndex: queue.index < 0 ? 0 : queue.index,
        initialPosition: startPosition,
      );
      if (generation != _generation) return;
      await player.setLoopMode(
        queue.repeat == RepeatMode.one ? LoopMode.one : LoopMode.off,
      );
      handler?.queue.add([for (final t in queue.tracks) mediaItemFor(t)]);
      if (current != null) handler?.mediaItem.add(mediaItemFor(current!));
      if (autoplay) {
        _wantsPlaying = true;
        _armLoadWatchdog();
        await player.play();
      }
    } on Object catch (error) {
      debugPrint('Sonara playback error: $error');
      if (generation == _generation) await _recoverFromFailure();
    }
    notifyListeners();
  }

  /// If a stream neither plays nor errors within 30 seconds
  /// (dead node, stalled connection), treat it as failed instead
  /// of spinning forever. One timer, only while loading.
  void _armLoadWatchdog() {
    _cancelLoadWatchdog();
    final positionAtArm = player.position;
    // 18s: long enough for a slow redirect chain on mobile data,
    // short enough that a dead stream never looks like a hang.
    // Also catches mid-track stalls (buffering, position frozen).
    _loadWatchdog = Timer(const Duration(seconds: 18), () {
      if (!_wantsPlaying) return;
      final state = player.processingState;
      final stalled =
          (state == ProcessingState.loading ||
              state == ProcessingState.buffering) &&
          player.position <= positionAtArm + const Duration(seconds: 1);
      if (stalled) {
        debugPrint('Sonara load watchdog fired for ${current?.id}');
        _recoverFromFailure();
      }
    });
  }

  void _cancelLoadWatchdog() {
    _loadWatchdog?.cancel();
    _loadWatchdog = null;
  }

  void _onPlaybackError(Object error) {
    debugPrint('Sonara stream error: $error');
    _recoverFromFailure();
  }

  /// Retry the current track once with a freshly resolved stream
  /// URL, then skip to the next track that has not failed, always
  /// telling the user what happened. Never stalls silently.
  Future<void> _recoverFromFailure() async {
    if (queue.isEmpty || !_wantsPlaying) return;
    if (_recovering) {
      // Never drop a failure silently: run once more after.
      _recoveryPending = true;
      return;
    }
    _recovering = true;
    _cancelLoadWatchdog();
    try {
      final failed = current;
      if (failed == null) return;
      if (failed.source == TrackSource.online &&
          !_retriedTrackIds.contains(failed.id)) {
        _retriedTrackIds.add(failed.id);
        final resumeAt = player.position;
        await _loadQueue(autoplay: true, startPosition: resumeAt);
        return;
      }
      _failedTrackIds.add(failed.id);
      var nextIndex = queue.tracks.indexWhere(
        (track) => !_failedTrackIds.contains(track.id),
        queue.index + 1,
      );
      if (nextIndex < 0) {
        // Wrap: earlier tracks may still play.
        nextIndex = queue.tracks.indexWhere(
          (track) => !_failedTrackIds.contains(track.id),
        );
      }
      if (nextIndex >= 0) {
        _setError('Could not play "${failed.title}". Skipped to next.');
        queue = queue.jumpTo(nextIndex);
        await _loadQueue(autoplay: true);
      } else {
        _wantsPlaying = false;
        await player.stop();
        _setError(
          'Could not play "${failed.title}". '
          'The stream may be offline — try another song.',
        );
      }
    } finally {
      _recovering = false;
      notifyListeners();
      if (_recoveryPending) {
        _recoveryPending = false;
        await _recoverFromFailure();
      }
    }
  }

  /// Starts playing [tracks] from [startIndex].
  Future<void> playTracks(
    List<Track> tracks, {
    int startIndex = 0,
    bool shuffle = false,
  }) async {
    if (tracks.isEmpty) return;
    _failedTrackIds.clear();
    _retriedTrackIds.clear();
    queue = QueueState.start(
      tracks,
      startIndex: startIndex,
      shuffle: shuffle,
      repeat: queue.repeat,
    );
    notifyListeners();
    await _loadQueue(autoplay: true);
  }

  Future<void> play() async {
    if (queue.isEmpty) return;
    lastError = null;
    _wantsPlaying = true;
    _armLoadWatchdog();
    try {
      await player.play();
    } on Object catch (error) {
      debugPrint('Sonara play error: $error');
      await _recoverFromFailure();
    }
    notifyListeners();
  }

  Future<void> pause() async {
    _wantsPlaying = false;
    _cancelLoadWatchdog();
    await player.pause();
    notifyListeners();
  }

  Future<void> togglePlay() => playing ? pause() : play();

  Future<void> stop() async {
    _wantsPlaying = false;
    _cancelLoadWatchdog();
    cancelSleepTimer();
    await player.stop();
    handler?.mediaItem.add(null);
    notifyListeners();
  }

  Future<void> seek(Duration position) async {
    if (isLive || queue.isEmpty) return;
    final duration = player.duration;
    var target = position < Duration.zero ? Duration.zero : position;
    if (duration != null && target > duration) target = duration;
    try {
      await player.seek(target);
      if (_wantsPlaying) _armLoadWatchdog();
    } on Object catch (error) {
      debugPrint('Sonara seek error: $error');
      await _recoverFromFailure();
    }
  }

  Future<void> skipNext() async {
    if (queue.isEmpty) return;
    final before = queue.index;
    queue = queue.skipNext();
    if (queue.index != before) {
      _wantsPlaying = true;
      _armLoadWatchdog();
      try {
        await player.seek(Duration.zero, index: queue.index);
        if (!playing) await player.play();
      } on Object catch (error) {
        debugPrint('Sonara skip error: $error');
        await _recoverFromFailure();
      }
    }
    notifyListeners();
  }

  Future<void> skipPrevious() async {
    // Restart the track when well into it, like every player does.
    if (!isLive && player.position > const Duration(seconds: 4)) {
      await player.seek(Duration.zero);
      return;
    }
    final before = queue.index;
    queue = queue.skipPrevious();
    if (queue.index != before) {
      _wantsPlaying = true;
      _armLoadWatchdog();
      try {
        await player.seek(Duration.zero, index: queue.index);
        if (!playing) await player.play();
      } on Object catch (error) {
        debugPrint('Sonara skip error: $error');
        await _recoverFromFailure();
      }
    }
    notifyListeners();
  }

  Future<void> jumpTo(int index) async {
    if (queue.isEmpty || index < 0 || index >= queue.tracks.length) return;
    queue = queue.jumpTo(index);
    _wantsPlaying = true;
    _armLoadWatchdog();
    try {
      await player.seek(Duration.zero, index: queue.index);
      if (!playing) await player.play();
    } on Object catch (error) {
      debugPrint('Sonara jump error: $error');
      await _recoverFromFailure();
    }
    notifyListeners();
  }

  Future<void> toggleShuffle() async {
    final wasPlaying = playing;
    final position = player.position;
    queue = queue.toggleShuffle();
    await _loadQueue(autoplay: wasPlaying);
    if (!isLive) await player.seek(position);
    notifyListeners();
  }

  Future<void> cycleRepeat() async {
    queue = queue.cycleRepeat();
    await player.setLoopMode(
      queue.repeat == RepeatMode.one ? LoopMode.one : LoopMode.off,
    );
    notifyListeners();
  }

  Future<void> playNext(Track track) async {
    queue = queue.playNext(track);
    await _reloadKeepingPosition();
  }

  Future<void> addToQueue(Track track) async {
    final wasEmpty = queue.isEmpty;
    queue = queue.addToQueue(track);
    if (wasEmpty) {
      await _loadQueue(autoplay: true);
    } else {
      await _reloadKeepingPosition();
    }
    notifyListeners();
  }

  Future<void> removeFromQueue(int index) async {
    queue = queue.removeAt(index);
    await _reloadKeepingPosition();
    notifyListeners();
  }

  Future<void> moveInQueue(int from, int to) async {
    queue = queue.move(from, to);
    await _reloadKeepingPosition();
    notifyListeners();
  }

  Future<void> clearUpcoming() async {
    queue = queue.clearUpcoming();
    await _reloadKeepingPosition();
    notifyListeners();
  }

  Future<void> _reloadKeepingPosition() async {
    if (queue.isEmpty) {
      await player.stop();
      return;
    }
    final wasPlaying = playing;
    final position = player.position;
    await _loadQueue(autoplay: wasPlaying);
    if (!isLive && position > Duration.zero) {
      await player.seek(position);
    }
  }

  void _onIndexChanged(int? index) {
    if (index == null || index == queue.index) return;
    if (index < 0 || index >= queue.tracks.length) return;
    queue = queue.copyWith(index: index);
    if (current != null) _onTrackPlayed?.call(current!);
    notifyListeners();
  }

  void _onCompleted() {
    // just_audio advances within the concatenating source by itself;
    // completion here means the whole queue finished.
    if (queue.repeat == RepeatMode.all &&
        queue.tracks.isNotEmpty &&
        _wantsPlaying) {
      queue = queue.copyWith(index: 0);
      _armLoadWatchdog();
      player.seek(Duration.zero, index: 0).then((_) => player.play());
    }
    notifyListeners();
  }

  Future<void> setSpeed(double speed) async {
    await player.setSpeed(speed.clamp(0.5, 3.0));
    notifyListeners();
  }

  Future<void> setSkipSilence(bool enabled) async {
    try {
      await player.setSkipSilenceEnabled(enabled);
    } on Object {
      // Unsupported on some platforms; the setting stays harmless.
    }
  }

  /// Applies an equalizer preset on Android. Returns false where the
  /// platform has no equalizer (web/desktop), so the UI can say so.
  Future<bool> applyEqualizerPreset(String preset) async {
    if (!_supportsEqualizer) return false;
    try {
      final parameters = await _equalizer.parameters;
      final gains = presetGainsForBands(preset, parameters.bands.length);
      for (var i = 0; i < parameters.bands.length; i++) {
        final band = parameters.bands[i];
        final clamped = gains[i]
            .clamp(parameters.minDecibels, parameters.maxDecibels)
            .toDouble();
        await band.setGain(clamped);
      }
      equalizerEnabled = preset != 'Flat';
      await _equalizer.setEnabled(equalizerEnabled);
      notifyListeners();
      return true;
    } on Object catch (error) {
      debugPrint('Sonara equalizer error: $error');
      return false;
    }
  }

  void setSleepTimer(int minutes) {
    cancelSleepTimer();
    sleepTimerMinutes = minutes;
    if (minutes <= 0) {
      notifyListeners();
      return;
    }
    sleepTimerEndsAt = DateTime.now().add(Duration(minutes: minutes));
    _sleepTimer = Timer(Duration(minutes: minutes), () async {
      sleepTimerMinutes = 0;
      sleepTimerEndsAt = null;
      await pause();
      notifyListeners();
    });
    notifyListeners();
  }

  void cancelSleepTimer() {
    _sleepTimer?.cancel();
    _sleepTimer = null;
    sleepTimerEndsAt = null;
    sleepTimerMinutes = 0;
  }

  @override
  void dispose() {
    _cancelLoadWatchdog();
    cancelSleepTimer();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    player.dispose();
    super.dispose();
  }
}

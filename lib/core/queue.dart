/// Play-queue logic: ordering, shuffle, repeat and navigation.
/// Kept free of player/plugin types so it is fully unit-testable.
library;

import 'dart:math';

import 'models.dart';

enum RepeatMode { off, all, one }

/// Immutable snapshot of queue state; every operation returns a new
/// snapshot, which keeps UI rebuilds predictable.
class QueueState {
  const QueueState({
    this.tracks = const [],
    this.index = -1,
    this.shuffle = false,
    this.repeat = RepeatMode.off,
    this.originalOrder = const [],
  });

  final List<Track> tracks;
  final int index;
  final bool shuffle;
  final RepeatMode repeat;

  /// Track ids in pre-shuffle order, for restoring on unshuffle.
  final List<String> originalOrder;

  Track? get current =>
      index >= 0 && index < tracks.length ? tracks[index] : null;

  bool get isEmpty => tracks.isEmpty;
  bool get hasNext => repeat == RepeatMode.all || index < tracks.length - 1;
  bool get hasPrevious => repeat == RepeatMode.all || index > 0;

  QueueState copyWith({
    List<Track>? tracks,
    int? index,
    bool? shuffle,
    RepeatMode? repeat,
    List<String>? originalOrder,
  }) {
    return QueueState(
      tracks: tracks ?? this.tracks,
      index: index ?? this.index,
      shuffle: shuffle ?? this.shuffle,
      repeat: repeat ?? this.repeat,
      originalOrder: originalOrder ?? this.originalOrder,
    );
  }

  /// Starts a fresh queue from [tracks] at [startIndex].
  static QueueState start(
    List<Track> tracks, {
    int startIndex = 0,
    bool shuffle = false,
    RepeatMode repeat = RepeatMode.off,
    Random? random,
  }) {
    if (tracks.isEmpty) return const QueueState();
    final index = startIndex.clamp(0, tracks.length - 1);
    if (!shuffle) {
      return QueueState(
        tracks: List.of(tracks),
        index: index,
        repeat: repeat,
        originalOrder: [for (final t in tracks) t.id],
      );
    }
    final current = tracks[index];
    final rest = [...tracks]..removeAt(index);
    rest.shuffle(random ?? Random());
    return QueueState(
      tracks: [current, ...rest],
      index: 0,
      shuffle: true,
      repeat: repeat,
      originalOrder: [for (final t in tracks) t.id],
    );
  }

  QueueState toggleShuffle({Random? random}) {
    if (tracks.length < 2) return copyWith(shuffle: !shuffle);
    final currentTrack = current;
    if (!shuffle) {
      final rest = tracks.where((t) => t.id != currentTrack?.id).toList()
        ..shuffle(random ?? Random());
      return copyWith(
        tracks: [if (currentTrack != null) currentTrack, ...rest],
        index: 0,
        shuffle: true,
        originalOrder: originalOrder.isEmpty
            ? [for (final t in tracks) t.id]
            : originalOrder,
      );
    }
    final byId = {for (final t in tracks) t.id: t};
    final restored = <Track>[
      for (final id in originalOrder)
        if (byId.containsKey(id)) byId[id]!,
      // Anything queued while shuffled keeps its place at the end.
      ...tracks.where((t) => !originalOrder.contains(t.id)),
    ];
    return copyWith(
      tracks: restored,
      index: restored.indexWhere((t) => t.id == currentTrack?.id),
      shuffle: false,
    );
  }

  QueueState cycleRepeat() => copyWith(
        repeat: switch (repeat) {
          RepeatMode.off => RepeatMode.all,
          RepeatMode.all => RepeatMode.one,
          RepeatMode.one => RepeatMode.off,
        },
      );

  /// Index to play after the current track ends naturally, or null
  /// when playback should stop. Repeat-one is handled by the player
  /// looping, so it returns the same index here.
  int? nextIndexOnComplete() {
    if (tracks.isEmpty) return null;
    if (repeat == RepeatMode.one) return index;
    if (index < tracks.length - 1) return index + 1;
    if (repeat == RepeatMode.all) return 0;
    return null;
  }

  /// Manual skip forward; wraps only with repeat-all.
  QueueState skipNext() {
    if (tracks.isEmpty) return this;
    if (index < tracks.length - 1) return copyWith(index: index + 1);
    if (repeat == RepeatMode.all) return copyWith(index: 0);
    return this;
  }

  QueueState skipPrevious() {
    if (tracks.isEmpty) return this;
    if (index > 0) return copyWith(index: index - 1);
    if (repeat == RepeatMode.all) return copyWith(index: tracks.length - 1);
    return copyWith(index: 0);
  }

  QueueState jumpTo(int target) {
    if (target < 0 || target >= tracks.length) return this;
    return copyWith(index: target);
  }

  /// Inserts [track] right after the current one ("Play next").
  QueueState playNext(Track track) {
    if (tracks.isEmpty) {
      return QueueState(tracks: [track], index: 0, repeat: repeat);
    }
    final updated = [...tracks]..insert(index + 1, track);
    return copyWith(tracks: updated);
  }

  QueueState addToQueue(Track track) {
    if (tracks.isEmpty) {
      return QueueState(tracks: [track], index: 0, repeat: repeat);
    }
    return copyWith(tracks: [...tracks, track]);
  }

  /// Removes the track at [target]. Removing the current track keeps
  /// the index pointing at whatever slid into its place.
  QueueState removeAt(int target) {
    if (target < 0 || target >= tracks.length) return this;
    final updated = [...tracks]..removeAt(target);
    if (updated.isEmpty) return const QueueState();
    var newIndex = index;
    if (target < index) newIndex = index - 1;
    if (newIndex >= updated.length) newIndex = updated.length - 1;
    return copyWith(tracks: updated, index: newIndex);
  }

  QueueState move(int from, int to) {
    if (from < 0 || from >= tracks.length) return this;
    final updated = [...tracks];
    final track = updated.removeAt(from);
    final target = to.clamp(0, updated.length);
    updated.insert(target, track);
    final currentId = current?.id;
    return copyWith(
      tracks: updated,
      index: updated.indexWhere((t) => t.id == currentId),
    );
  }

  QueueState clearUpcoming() {
    if (current == null) return const QueueState();
    return copyWith(tracks: [current!], index: 0);
  }
}

/// Sleep-timer choices in minutes (0 = off).
const List<int> sleepTimerChoices = [0, 5, 10, 15, 30, 45, 60, 90];

String sleepTimerLabel(int minutes) =>
    minutes == 0 ? 'Off' : '$minutes minutes';

import 'dart:math';

import '../database/app_database.dart';
import 'player_state.dart';

class RemovedQueueEntry {
  const RemovedQueueEntry({required this.track, required this.index});

  final Track track;
  final int index;
}

class PlaybackQueue {
  PlaybackQueue({Random? random}) : _random = random ?? Random();

  final Random _random;

  List<Track> _originalQueue = [];
  List<Track> _activeQueue = [];
  int _currentIndex = -1;
  bool _shuffleEnabled = false;
  RepeatModeSetting _repeatMode = RepeatModeSetting.off;
  final List<RemovedQueueEntry> _undoStack = [];

  List<Track> get queue => List.unmodifiable(_activeQueue);
  int get currentIndex => _currentIndex;
  bool get shuffleEnabled => _shuffleEnabled;
  RepeatModeSetting get repeatMode => _repeatMode;
  bool get canUndoRemoval => _undoStack.isNotEmpty;

  Track? get currentTrack {
    if (_currentIndex < 0 || _currentIndex >= _activeQueue.length) return null;
    return _activeQueue[_currentIndex];
  }

  List<Track> get previousTracks {
    if (_currentIndex <= 0) return const [];
    return List.unmodifiable(_activeQueue.sublist(0, _currentIndex));
  }

  List<Track> get upcomingTracks {
    if (_currentIndex < 0 || _currentIndex + 1 >= _activeQueue.length) {
      return const [];
    }
    return List.unmodifiable(_activeQueue.sublist(_currentIndex + 1));
  }

  void setQueue(List<Track> tracks, {int initialIndex = 0}) {
    _undoStack.clear();
    if (tracks.isEmpty) {
      clearAll();
      return;
    }

    final safeIndex = initialIndex.clamp(0, tracks.length - 1);
    _originalQueue = List<Track>.of(tracks);

    if (_shuffleEnabled) {
      final selected = _originalQueue[safeIndex];
      final rest = List<Track>.of(_originalQueue)..removeAt(safeIndex);
      rest.shuffle(_random);
      _activeQueue = [selected, ...rest];
      _currentIndex = 0;
    } else {
      _activeQueue = List<Track>.of(_originalQueue);
      _currentIndex = safeIndex;
    }
  }

  void restoreSnapshot({
    required List<Track> tracks,
    required int currentIndex,
    required bool shuffleEnabled,
    required RepeatModeSetting repeatMode,
  }) {
    _undoStack.clear();
    _shuffleEnabled = shuffleEnabled;
    _repeatMode = repeatMode;
    if (tracks.isEmpty) {
      clearAll();
      return;
    }
    _originalQueue = List<Track>.of(tracks);
    _activeQueue = List<Track>.of(tracks);
    _currentIndex = currentIndex.clamp(0, tracks.length - 1);
  }

  bool playNext(Track track) {
    if (_activeQueue.isEmpty || _currentIndex < 0) {
      _originalQueue = [track];
      _activeQueue = [track];
      _currentIndex = 0;
      return true;
    }

    final insertAt = _currentIndex + 1;
    _activeQueue.insert(insertAt, track);
    _originalQueue.add(track);
    return false;
  }

  bool addToEnd(Track track) {
    if (_activeQueue.isEmpty || _currentIndex < 0) {
      _originalQueue = [track];
      _activeQueue = [track];
      _currentIndex = 0;
      return true;
    }

    _activeQueue.add(track);
    _originalQueue.add(track);
    return false;
  }

  void reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 ||
        oldIndex >= _activeQueue.length ||
        newIndex < 0 ||
        newIndex > _activeQueue.length) {
      return;
    }

    var targetIndex = newIndex;
    if (targetIndex > oldIndex) {
      targetIndex -= 1;
    }
    if (oldIndex == targetIndex) return;

    final moved = _activeQueue.removeAt(oldIndex);
    _activeQueue.insert(targetIndex, moved);

    if (_currentIndex == oldIndex) {
      _currentIndex = targetIndex;
    } else if (oldIndex < _currentIndex && targetIndex >= _currentIndex) {
      _currentIndex -= 1;
    } else if (oldIndex > _currentIndex && targetIndex <= _currentIndex) {
      _currentIndex += 1;
    }

    if (!_shuffleEnabled) {
      _originalQueue = List<Track>.of(_activeQueue);
    }
  }

  bool removeAt(int index) {
    if (index < 0 || index >= _activeQueue.length) return false;

    final removed = _activeQueue.removeAt(index);

    final origIdx = _originalQueue.indexWhere((t) => t.id == removed.id);
    if (origIdx >= 0) {
      _originalQueue.removeAt(origIdx);
    }

    _undoStack.add(RemovedQueueEntry(track: removed, index: index));
    if (_undoStack.length > 20) {
      _undoStack.removeAt(0);
    }

    if (_activeQueue.isEmpty) {
      _currentIndex = -1;
      return true;
    }

    if (index == _currentIndex) {
      if (_currentIndex >= _activeQueue.length) {
        _currentIndex = _activeQueue.length - 1;
      }
      return true;
    }

    if (index < _currentIndex) {
      _currentIndex -= 1;
    }
    return false;
  }

  bool removeMultiple(Set<int> indices) {
    final sortedDesc = indices.toList()..sort((a, b) => b.compareTo(a));
    var affectedCurrent = false;
    for (final index in sortedDesc) {
      if (removeAt(index)) {
        affectedCurrent = true;
      }
    }
    return affectedCurrent;
  }

  bool undoLastRemoval() {
    if (_undoStack.isEmpty) return false;
    final entry = _undoStack.removeLast();
    final insertAt = entry.index.clamp(0, _activeQueue.length);
    _activeQueue.insert(insertAt, entry.track);
    _originalQueue.add(entry.track);
    if (_currentIndex == -1) {
      _currentIndex = 0;
    } else if (insertAt <= _currentIndex) {
      _currentIndex += 1;
    }
    return true;
  }

  void clearAll() {
    _originalQueue = [];
    _activeQueue = [];
    _currentIndex = -1;
    _undoStack.clear();
  }

  void toggleShuffle() {
    _shuffleEnabled = !_shuffleEnabled;
    if (_activeQueue.isEmpty || _currentIndex < 0) return;

    final current = _activeQueue[_currentIndex];
    if (_shuffleEnabled) {
      final rest = List<Track>.of(_activeQueue)..removeAt(_currentIndex);
      rest.shuffle(_random);
      _activeQueue = [current, ...rest];
      _currentIndex = 0;
    } else {
      _activeQueue = List<Track>.of(_originalQueue);
      final restoredIndex = _activeQueue.indexWhere((t) => t.id == current.id);
      _currentIndex = restoredIndex >= 0 ? restoredIndex : 0;
    }
  }

  void cycleRepeatMode() {
    _repeatMode = _repeatMode.next;
  }

  void setRepeatMode(RepeatModeSetting mode) {
    _repeatMode = mode;
  }

  bool jumpToIndex(int index) {
    if (index < 0 || index >= _activeQueue.length) return false;
    _currentIndex = index;
    return true;
  }

  bool moveNext({bool autoAdvance = false}) {
    if (_activeQueue.isEmpty || _currentIndex < 0) return false;

    if (autoAdvance && _repeatMode == RepeatModeSetting.one) {
      return true;
    }

    if (_currentIndex + 1 < _activeQueue.length) {
      _currentIndex += 1;
      return true;
    }

    if (_repeatMode == RepeatModeSetting.all) {
      if (_shuffleEnabled && _activeQueue.length > 2) {
        final lastPlayed = _activeQueue.last;
        final nextRound = List<Track>.of(_activeQueue)..shuffle(_random);
        if (nextRound.first.id == lastPlayed.id) {
          final swap = nextRound.removeAt(0);
          nextRound.add(swap);
        }
        _activeQueue = nextRound;
      }
      _currentIndex = 0;
      return true;
    }

    return false;
  }

  bool movePrevious() {
    if (_activeQueue.isEmpty || _currentIndex < 0) return false;

    if (_currentIndex > 0) {
      _currentIndex -= 1;
      return true;
    }

    if (_repeatMode == RepeatModeSetting.all) {
      _currentIndex = _activeQueue.length - 1;
      return true;
    }

    return false;
  }

  void syncTrackMetadata(Track updated) {
    for (var i = 0; i < _activeQueue.length; i++) {
      if (_activeQueue[i].id == updated.id) {
        _activeQueue[i] = updated;
      }
    }
    for (var i = 0; i < _originalQueue.length; i++) {
      if (_originalQueue[i].id == updated.id) {
        _originalQueue[i] = updated;
      }
    }
  }
}

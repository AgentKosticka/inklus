// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

import '../models/id.dart';
import '../models/note.dart';
import 'app_errors.dart';
import 'app_paths.dart';

/// Record and play of audio of notes (all local, without network).
///
/// Singleton: there's only one bug and one playback at a time. The IU hears this [ChangeNotifier]
/// (status) and [position] (live).
class AudioService extends ChangeNotifier {
  AudioService._();
  static final instance = AudioService._();

  AudioRecorder? _recorder;
  AudioPlayer? _player;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<void>? _doneSub;

  /// Reregistration currently under way: note, start (ms from epoch) and file.
  ({int startedAt, String path})? _recording;
  bool get isRecording => _recording != null;
  int? get recordingStartedAt => _recording?.startedAt;

  AudioRecording? _playing;
  AudioRecording? get playing => _playing;
  bool _paused = false;
  bool get isPaused => _paused;

  /// Position of current reproduction.
  final position = ValueNotifier<Duration>(Duration.zero);

  /// Start filming for [noteId]. Loan [AppError] If there's no permission.
  Future<void> start(String noteId) async {
    if (isRecording) return;
    await stopPlayback();
    final rec = _recorder ??= AudioRecorder();
    if (!await rec.hasPermission()) throw const AppError(AppErrorCode.micPermission);
    final dir = await AppPaths.audio(noteId);
    // Linux record with an opinion: WAV writes without ffmpeg (16 kHz ).
    final linux = Platform.isLinux;
    final path = '${dir.path}/${newId('rec')}.${linux ? 'wav' : 'm4a'}';
    final startedAt = DateTime.now().millisecondsSinceEpoch;
    await rec.start(
        linux
            ? const RecordConfig(encoder: AudioEncoder.wav, sampleRate: 16000, numChannels: 1)
            : const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 64000, numChannels: 1),
        path: path);
    _recording = (startedAt: startedAt, path: path);
    notifyListeners();
  }

  /// Finish the recording and return your tab (null if there was no).
  Future<AudioRecording?> stop() async {
    final r = _recording;
    if (r == null) return null;
    _recording = null;
    await _recorder?.stop();
    notifyListeners();
    return AudioRecording(
      id: r.path.split('/').last.split('.').first,
      path: r.path,
      startedAt: r.startedAt,
      durationMs: DateTime.now().millisecondsSinceEpoch - r.startedAt,
    );
  }

  /// Reproduction [rec] from [from] (or continues if it was currently the current and was at
  /// pause).
  Future<void> play(String noteId, AudioRecording rec, {Duration? from}) async {
    if (isRecording) return;
    final player = _player ??= AudioPlayer();
    _posSub ??= player.onPositionChanged.listen((p) => position.value = p);
    _doneSub ??= player.onPlayerComplete.listen((_) {
      _paused = true;
      position.value = Duration(milliseconds: _playing?.durationMs ?? 0);
      notifyListeners();
    });
    if (_playing?.id == rec.id && _paused && from == null) {
      await player.resume();
    } else {
      _playing = rec;
      await player.play(DeviceFileSource(rec.path),
          position: from ?? Duration.zero);
      position.value = from ?? Duration.zero;
    }
    _paused = false;
    notifyListeners();
  }

  Future<void> pause() async {
    await _player?.pause();
    _paused = true;
    notifyListeners();
  }

  Future<void> seek(Duration to) async {
    position.value = to;
    await _player?.seek(to);
  }

  /// Close the playback (bar goes).
  Future<void> stopPlayback() async {
    if (_playing == null) return;
    await _player?.stop();
    _playing = null;
    _paused = false;
    position.value = Duration.zero;
    notifyListeners();
  }

  /// Delete a record file (the tab is removed by the controller).
  Future<void> deleteFile(String noteId, AudioRecording rec) async {
    if (_playing?.id == rec.id) await stopPlayback();
    final f = File(rec.path);
    if (await f.exists()) await f.delete();
  }
}

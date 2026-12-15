import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../data/content_repository.dart';
import '../models/story.dart';

/// Downloads a clip on first play, verifies it, and keeps it on the phone.
class AudioRepository {
  AudioRepository._();
  static final AudioRepository instance = AudioRepository._();

  Directory? _dir;
  bool _ready = false;

  /// Warm-up called once at startup: makes sure the audio directory exists so
  /// the first play does not pay for it, and so a read-only filesystem fails
  /// here rather than mid-story.
  Future<void> load() async {
    if (_ready || kIsWeb) return;
    await _audioDir();
    _ready = true;
  }

  Future<Directory> _audioDir() async {
    if (_dir != null) return _dir!;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}/audio');
    if (!await dir.exists()) await dir.create(recursive: true);
    _dir = dir;
    return dir;
  }

  String clipFileName(Story story, String voiceId) =>
      '${story.clipName(voiceId)}.ogg';

  Future<File?> existing(Story story, String voiceId) async {
    if (kIsWeb) return null;
    final dir = await _audioDir();
    final f = File('${dir.path}/${clipFileName(story, voiceId)}');
    return await f.exists() ? f : null;
  }

  Future<int> downloadedBytes() async {
    if (kIsWeb) return 0;
    final dir = await _audioDir();
    var total = 0;
    await for (final e in dir.list()) {
      if (e is File && e.path.endsWith('.ogg')) total += await e.length();
    }
    return total;
  }

  Future<int> downloadedCount() async {
    if (kIsWeb) return 0;
    final dir = await _audioDir();
    var n = 0;
    await for (final e in dir.list()) {
      if (e is File && e.path.endsWith('.ogg')) n++;
    }
    return n;
  }

  Future<void> clear() async {
    if (kIsWeb) return;
    final dir = await _audioDir();
    await for (final e in dir.list()) {
      if (e is File && e.path.endsWith('.ogg')) await e.delete();
    }
  }

  Future<File> ensureLocal(
    Story story,
    String voiceId, {
    void Function(double progress)? onProgress,
  }) =>
      ensureLocalByName(clipFileName(story, voiceId), onProgress: onProgress);

  Future<File> ensureLocalByName(
    String name, {
    void Function(double progress)? onProgress,
  }) async {
    final dir = await _audioDir();
    final file = File('${dir.path}/$name');
    if (await file.exists()) return file;

    final info = ContentRepository.instance.clipFor(name);
    if (info == null) {
      throw AudioUnavailable('no clip for $name', AudioFailure.noClip);
    }

    final tmp = File('${dir.path}/$name.part');
    final client = http.Client();
    try {
      final resp = await client.send(http.Request('GET', Uri.parse(info.url)));
      if (resp.statusCode != 200) {
        throw AudioUnavailable('http ${resp.statusCode}', AudioFailure.http);
      }
      final total = resp.contentLength ?? info.bytes;
      final sink = tmp.openWrite();
      var received = 0;
      await for (final chunk in resp.stream) {
        received += chunk.length;
        sink.add(chunk);
        if (total > 0 && onProgress != null) onProgress(received / total);
      }
      await sink.flush();
      await sink.close();

      if (info.sha256.isNotEmpty) {
        final digest = sha256.convert(await tmp.readAsBytes()).toString();
        if (digest != info.sha256) {
          await tmp.delete();
          throw AudioUnavailable('checksum mismatch', AudioFailure.checksum);
        }
      }
      return await tmp.rename(file.path);
    } on AudioUnavailable {
      rethrow;
    } catch (e) {
      throw AudioUnavailable('$e', AudioFailure.network);
    } finally {
      client.close();
    }
  }
}

enum AudioFailure { noClip, network, http, checksum, playback, unsupported }

class AudioUnavailable implements Exception {
  final String message;
  final AudioFailure kind;
  AudioUnavailable(this.message, [this.kind = AudioFailure.noClip]);
  @override
  String toString() => message;
}

// 鳴らす係。WAV を一時フォルダに書いて audioplayers で再生する。
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';

import 'synth.dart';
import 'theory.dart';

abstract class Sound {
  Future<void> chord(Chord c);
  Future<void> loop(List<Chord> prog, double secPerChord);
  Future<void> stop();
}

/// テスト・撮影用。何も鳴らさない。
class SilentSound implements Sound {
  @override
  Future<void> chord(Chord c) async {}
  @override
  Future<void> loop(List<Chord> prog, double secPerChord) async {}
  @override
  Future<void> stop() async {}
}

class PlayerSound implements Sound {
  final _one = AudioPlayer();
  final _loop = AudioPlayer();
  final _cache = <Chord, String>{};
  Directory? _dir;
  int _n = 0;

  Future<String> _write(String name, Uint8List bytes) async {
    _dir ??= await Directory(
            '${(await getTemporaryDirectory()).path}/fifths_circle')
        .create(recursive: true);
    final f = File('${_dir!.path}/$name.wav');
    await f.writeAsBytes(bytes);
    return f.path;
  }

  @override
  Future<void> chord(Chord c) async {
    final path = _cache[c] ??=
        await _write('chord_${c.ring.index}_${c.pos}', renderChord(voicing(c)));
    await _one.stop();
    await _one.play(DeviceFileSource(path));
  }

  @override
  Future<void> loop(List<Chord> prog, double secPerChord) async {
    // 同じ名前だと前の音が残ることがあるので毎回別名にする
    final path = await _write('loop_${_n++}',
        renderProgression([for (final c in prog) voicing(c)], secPerChord));
    await _loop.stop();
    await _loop.setReleaseMode(ReleaseMode.loop);
    await _loop.play(DeviceFileSource(path));
  }

  @override
  Future<void> stop() => _loop.stop();
}

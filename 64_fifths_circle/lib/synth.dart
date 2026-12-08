// 波形を自分で計算して WAV(16bit モノラル)のバイト列にする。
import 'dart:math';
import 'dart:typed_data';

import 'defs.dart';

double _freq(int midi) => 440.0 * pow(2, (midi - 69) / 12);

/// notes を t0 秒から len 秒ぶん buf に足し込む(打鍵1回ぶん)。
void _strike(Float64List buf, List<int> notes, double t0, double len) {
  final s0 = (t0 * sampleRate).round();
  final n = (len * sampleRate).round();
  for (var k = 0; k < notes.length; k++) {
    final f = _freq(notes[k]);
    final g = k == 0 ? bassGain : upperGain;
    for (var i = 0; i < n && s0 + i < buf.length; i++) {
      final t = i / sampleRate;
      var env = exp(-decayPerSec * t);
      if (t < attackSec) env *= t / attackSec;
      final rest = len - t;
      if (rest < releaseSec) env *= rest / releaseSec;
      var v = 0.0;
      for (var h = 0; h < harmonics.length; h++) {
        // 高い倍音ほど早く消える
        v += harmonics[h] * exp(-h * 1.5 * t) * sin(2 * pi * f * (h + 1) * t);
      }
      buf[s0 + i] += g * env * v;
    }
  }
}

Uint8List _toWav(Float64List buf) {
  final peak = buf.fold<double>(1e-9, (m, v) => max(m, v.abs()));
  final scale = 0.8 * 32767 / peak;
  final data = ByteData(44 + buf.length * 2);
  void str(int o, String s) {
    for (var i = 0; i < s.length; i++) {
      data.setUint8(o + i, s.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  data.setUint32(4, 36 + buf.length * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  data.setUint32(16, 16, Endian.little);
  data.setUint16(20, 1, Endian.little); // PCM
  data.setUint16(22, 1, Endian.little); // モノラル
  data.setUint32(24, sampleRate, Endian.little);
  data.setUint32(28, sampleRate * 2, Endian.little);
  data.setUint16(32, 2, Endian.little);
  data.setUint16(34, 16, Endian.little);
  str(36, 'data');
  data.setUint32(40, buf.length * 2, Endian.little);
  for (var i = 0; i < buf.length; i++) {
    data.setInt16(44 + i * 2, (buf[i] * scale).round().clamp(-32768, 32767), Endian.little);
  }
  return data.buffer.asUint8List();
}

/// コード1つを試し聴きする長さで。
Uint8List renderChord(List<int> notes) {
  final buf = Float64List((chordPreviewSec * sampleRate).round());
  _strike(buf, notes, 0, chordPreviewSec);
  return _toWav(buf);
}

/// 進行をまるごと1本に(ループ再生用)。1コード = secPerChord 秒。
Uint8List renderProgression(List<List<int>> chords, double secPerChord) {
  final buf = Float64List((chords.length * secPerChord * sampleRate).round());
  final hit = secPerChord / strikesPerChord;
  for (var c = 0; c < chords.length; c++) {
    for (var s = 0; s < strikesPerChord; s++) {
      _strike(buf, chords[c], c * secPerChord + s * hit, hit);
    }
  }
  return _toWav(buf);
}

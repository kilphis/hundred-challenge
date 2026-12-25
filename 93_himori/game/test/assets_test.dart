// 絵のファイルが defs の表と合っているか(窓なし・ゲーム起動なし)。
import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:himori/anim_bank.dart';
import 'package:himori/defs.dart';

int _pngW(File f) => ByteData.sublistView(f.readAsBytesSync(), 16, 24).getUint32(0);
int _pngH(File f) => ByteData.sublistView(f.readAsBytesSync(), 16, 24).getUint32(4);

void main() {
  final all = <ActorDef>[heroDef, mageDef, ...kMonsters.values.map((m) => m.actor)];
  // どの体も必ず要る動き(cast は魔法使い・水の精だけ、howl は狼だけ)
  const must = [AState.idle, AState.move, AState.attack, AState.hurt, AState.die];

  for (final d in all) {
    test('${d.id}: 必要な動きの PNG と JSON が揃い、寸法が合う', () {
      final dirs = switch (d.dirMode) {
        DirMode.human => ['', '_b', '_s'],
        DirMode.side => [''],
        DirMode.wolf5 => ['_e', '_ne', '_n', '_se', '_s'],
      };
      for (final s in must) {
        for (final x in dirs) {
          final key = '${d.file}_${d.animName(s)}$x';
          final png = File('assets/sprites/$key.png'), js = File('assets/sprites/$key.json');
          expect(png.existsSync(), isTrue, reason: '$key.png が無い');
          expect(js.existsSync(), isTrue, reason: '$key.json が無い');
          final m = jsonDecode(js.readAsStringSync()) as Map<String, dynamic>;
          expect(_pngW(png), (m['frame_w'] as int) * (m['frames'] as int), reason: '$key の幅 ≠ frame_w×frames');
          expect(_pngH(png), m['frame_h'], reason: '$key の高さ ≠ frame_h');
          final hit = d.hitFrame[s];
          if (hit != null) expect(hit <= (m['frames'] as int), isTrue, reason: '$key の hit_frame が範囲外');
        }
      }
    });
  }

  test('kAnimBase は全状態を持つ', () {
    for (final s in AState.values) {
      expect(kAnimBase.containsKey(s), isTrue, reason: '$s');
    }
  });

  test('接地線: 人・モンスターの絵は下から 3 マス上が足元(狼を除く)', () {
    for (final d in all.where((e) => e.dirMode != DirMode.wolf5)) {
      final m = jsonDecode(File('assets/sprites/${d.file}.meta.json').readAsStringSync()) as Map<String, dynamic>;
      expect(m['foot_y'], kFootFromBottom, reason: d.id);
      expect(m['body_r'], d.bodyR, reason: '${d.id} の body_r が defs と違う');
    }
  });

  test('レベル・経験値の表', () {
    expect(expToNext(1), 5);
    expect(levelScale(1), 1.0);
    expect(levelScale(6), greaterThan(1.5));
  });

  test('AnimBank.fileKeys は人 3 方向・狼 5 方向を含む', () {
    final k = AnimBank.fileKeys(heroDef);
    expect(k, containsAll(['hero_walk', 'hero_walk_b', 'hero_walk_s']));
    expect(AnimBank.fileKeys(wolfDef.actor), contains('wolf_pounce_ne'));
  });
}

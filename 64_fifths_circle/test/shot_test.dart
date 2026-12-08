// ウィンドウを開かずに画面を描いて shots/*.png に保存する。
// flutter test --update-goldens test/shot_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fifths_circle/main.dart';
import 'package:fifths_circle/sound.dart';
import 'package:fifths_circle/state.dart';
import 'package:fifths_circle/theory.dart';
import 'package:flutter/services.dart';

Future<void> _font() async {
  final bytes = File('/System/Library/Fonts/ヒラギノ角ゴシック W4.ttc').readAsBytesSync();
  final l = FontLoader('Hira')..addFont(Future.value(ByteData.sublistView(bytes)));
  await l.load();
}

void main() {
  testWidgets('shot', (t) async {
    await _font();
    await t.binding.setSurfaceSize(const Size(1240, 860));
    final st = AppState(SilentSound());
    // C長調で C → Am → F と置いた場面
    for (final c in const [Chord(Ring.major, 0), Chord(Ring.minor, 0), Chord(Ring.major, 11)]) {
      st.tapChord(c);
    }
    await t.pumpWidget(FifthsApp(st, fontFamily: 'Hira'));
    await t.pump();
    await expectLater(find.byType(FifthsApp), matchesGoldenFile('../shots/main.png'));
  });
}

// テストの共通部品: ゲームを起動して(窓を出さず)進める・画面を PNG に撮る。
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flame/game.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himori/fire.dart';
import 'package:himori/game.dart';

final shotKey = GlobalKey();

/// 1280×720(仮想 320×180 の 4 倍)でゲームを起動し、読み込みが終わるまで待つ。
Future<HimoriGame> boot(WidgetTester tester, {bool dark = true, bool autostart = true}) async {
  tester.view.physicalSize = const Size(1280, 720);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final game = HimoriGame(autostart: autostart);
  await tester.runAsync(() async {
    await loadFont();
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: RepaintBoundary(key: shotKey, child: GameWidget(game: game)),
    ));
    for (var i = 0; i < 400 && !game.isLoaded; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await tester.pump();
    }
    expect(game.isLoaded, isTrue, reason: 'ゲームの読み込みが終わらない');
    await settle(game);
  });
  if (!dark) game.world.children.whereType<LightLayer>().toList().forEach((e) => e.removeFromParent());
  return game;
}

/// 足したコンポーネントが全部マウントされる(画像の読み込みは実時間がかかる)まで、時間を進めずに待つ。
/// spawn のあとは必ず呼ぶ。
Future<void> settle(HimoriGame game) async {
  for (var i = 0; i < 600; i++) {
    game.update(0);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    final ok = game.world.isMounted && game.world.children.every((c) => c.isMounted);
    if (ok && i >= 3) return;
  }
  fail('コンポーネントのマウントが終わらない');
}

/// 秒数ぶん 60fps で進める。
Future<void> step(HimoriGame game, double sec) async {
  final n = (sec * 60).round();
  for (var i = 0; i < n; i++) {
    game.update(1 / 60);
    if (i % 4 == 0) await Future<void>.delayed(Duration.zero);
  }
}

/// 画面を PNG にして shots/ に書く。
Future<void> snap(WidgetTester tester, String name) async {
  await tester.runAsync(() async {
    await tester.pump(const Duration(milliseconds: 16));
    final b = shotKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final img = await b.toImage(pixelRatio: 1.0);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    File('shots/$name.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(data!.buffer.asUint8List());
  });
}

bool _fontLoaded = false;

/// 日本語の文字が撮影で□にならないよう、ゲームと同じフォントを読む。
Future<void> loadFont() async {
  if (_fontLoaded) return;
  _fontLoaded = true;
  final l = FontLoader('Plemol')..addFont(rootBundle.load('assets/font.ttf'));
  await l.load();
}

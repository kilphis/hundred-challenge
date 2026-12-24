// 雨の夜: 画面に雨の筋を流し、地面に雨粒と波紋を出す。
import 'dart:ui';

import 'package:flame/components.dart';

import 'defs.dart';
import 'fx.dart';
import 'game.dart';

class Rain extends PositionComponent {
  Rain(this.game) : super(position: Vector2.zero()) {
    priority = 17000; // 光の層の上
  }
  final HimoriGame game;
  double _t = 0, _drop = 0;
  final Paint _paint = Paint()
    ..color = const Color(0x668FB8FF)
    ..strokeWidth = 0.7;

  @override
  void update(double dt) {
    if (!game.playing) return;
    _t += dt;
    _drop -= dt;
    if (_drop > 0) return;
    _drop = 0.07;
    final at = Vector2(game.rng.nextDouble() * kWorldW, 50 + game.rng.nextDouble() * (kWorldH - 50));
    game.addFx(FxOnce(game.rng.nextInt(4) == 0 ? 'ripple' : 'rain_hit', at, scale: 0.6));
  }

  @override
  void render(Canvas canvas) {
    for (var i = 0; i < 170; i++) {
      final x = (i * 67.0 - _t * 60) % kWorldW;
      final y = (i * 41.0 + _t * 260 + (i % 7) * 13) % kWorldH;
      canvas.drawLine(Offset(x, y), Offset(x - 1.6, y + 7), _paint);
    }
  }
}

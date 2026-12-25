// 大技の見た目を shots/ に撮る(窓なし): 溜めの輪、爆炎の瞬間。
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himori/defs.dart';

import 'helpers.dart';

void main() {
  testWidgets('大技の撮影(skill_wind.png / skill_burst.png)', (t) async {
    final g = await boot(t);
    await t.runAsync(() async {
      g.fire.power = 100;
      g.mage.magic = Magic.inferno;
      g.hero.position = g.fire.position + Vector2(-60, 30);
      g.mage.position = g.fire.position + Vector2(26, 20);
      g.hero.face(Vector2(1, 0));
      for (final (dx, dy) in const [(40, 0), (-30, 10), (10, -34), (20, 26), (-10, -10), (36, -22)]) {
        g.spawn('slime', at: g.hero.position + Vector2(dx.toDouble(), dy.toDouble())).stun = 99;
      }
      await settle(g);
      g.holdCast = true;
      g.press(cast: true);
      await step(g, kInfernoWind * 0.8);
    });
    await snap(t, 'skill_wind');
    g.holdCast = false;
    await t.runAsync(() => step(g, kInfernoWind * 0.2 + 0.08));
    await snap(t, 'skill_burst');
  });
}

// 画面を PNG に撮る(窓なし)。確認用: shots/roster.png(全員)・shots/combat.png(夜の戦い)。
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers.dart';

void main() {
  testWidgets('全員の見た目(roster.png)', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      g.hero.controlled = true;
      g.mage.controlled = true;
      g.fire.power = 100;
      g.hero.position = Vector2(40, 60);
      g.mage.position = Vector2(76, 60);
      g.hero.face(Vector2(1, 0.1)); // 横(右)
      g.mage.face(Vector2(0, -1)); // 後ろ
      g.spawn('slime', at: Vector2(40, 120));
      g.spawn('bat', at: Vector2(110, 50));
      g.spawn('goblin', at: Vector2(100, 125));
      g.spawn('spirit', at: Vector2(160, 70));
      g.spawn('troll', at: Vector2(160, 168));
      g.spawn('wolf', at: Vector2(285, 100)); // 火へ向かう向きで 5 方向のどれかになる
      g.spawn('wolf_black', at: Vector2(240, 95));
      g.spawn('wolf', at: Vector2(300, 150));
      g.spawn('wolf_alpha', at: Vector2(240, 176));
      g.spawn('wolf', at: Vector2(195, 172));
      await settle(g);
      await step(g, 0.3);
    });
    await snap(t, 'roster');
  });

  testWidgets('夜の戦い(combat.png)', (t) async {
    final g = await boot(t);
    await t.runAsync(() async {
      g.hero.controlled = true;
      g.mage.controlled = true;
      g.fire.power = 90;
      g.hero.position = Vector2(200, 170);
      g.mage.position = Vector2(236, 178);
      g.hero.face(Vector2(1, 0));
      g.mage.face(Vector2(1, 0));
      g.spawn('slime', at: Vector2(218, 172));
      g.spawn('goblin', at: Vector2(268, 178)).face(Vector2(-1, 0));
      g.spawn('bat', at: Vector2(190, 120));
      await settle(g);
      g.press(attack: true);
      await step(g, 0.28);
    });
    await snap(t, 'combat');
  });
}

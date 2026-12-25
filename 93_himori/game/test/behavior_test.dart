// キャラの動き(窓なし): 攻撃・盾・弱点・切り替え・レベル・全滅。
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himori/defs.dart';
import 'package:himori/game.dart';

import 'helpers.dart';

/// 勇者のまわりに敵を置く(焚き火から離れた所・勇者の右)。
Future<void> setup(WidgetTester t, HimoriGame g) async {
  g.fire.power = 100;
  g.hero.position = Vector2(160, 200);
  g.mage.position = g.fire.position + Vector2(26, 20);
  g.hero.face(Vector2(1, 0));
}

void main() {
  testWidgets('勇者の剣: 正面のスライムを倒し、経験値が入る', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      await setup(t, g);
      final s = g.spawn('slime', at: Vector2(176, 200));
      s.def.hitFrame; // 触れて存在を確認
      await settle(g);
      g.press(attack: true);
      await step(g, 0.6);
      expect(s.hp, lessThan(2), reason: '1 回目で削れる');
      g.press(attack: true);
      await step(g, 0.6);
      expect(s.alive, isFalse);
      expect(g.kills, 1);
      expect(g.exp, 1);
    });
  });

  testWidgets('盾ゴブリン: 前からの剣は防ぎ、魔法は通る', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      await setup(t, g);
      // ゴブリンは左向き(勇者の方)。勇者の剣は防がれる
      final gob = g.spawn('goblin', at: Vector2(176, 200));
      await settle(g);
      gob.face(Vector2(-1, 0)); // AI が向きを直すので、確かめる直前に向ける
      gob.invuln = 0;
      final hp0 = gob.hp;
      expect(gob.takeHit(1, g.hero.position, magic: false), isFalse, reason: '前からは防がれる');
      expect(gob.hp, hp0);
      expect(gob.takeHit(1, g.hero.position, magic: true), isTrue, reason: '魔法は通る');
      expect(gob.hp, hp0 - 1);
      // 後ろ(勇者がゴブリンの背中側)なら剣も通る
      gob.invuln = 0;
      gob.face(Vector2(1, 0));
      expect(gob.takeHit(1, g.hero.position, magic: false), isTrue, reason: '後ろからは通る');
    });
  });

  testWidgets('トロル: 背中は会心(×3)', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      await setup(t, g);
      final tr = g.spawn('troll', at: Vector2(176, 200));
      tr.face(Vector2(1, 0)); // 右向き = 勇者(左)に背を向けている
      await settle(g);
      tr.takeHit(1, g.hero.position, magic: false);
      expect(tr.hp, 20 - 3);
    });
  });

  testWidgets('光線: 一直線の敵に当たる。盾ゴブリンにも通る', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      await setup(t, g);
      g.mage.position = Vector2(100, 200);
      g.mage.face(Vector2(1, 0));
      g.mage.controlled = true;
      g.hero.controlled = false;
      final a = g.spawn('slime', at: Vector2(140, 200));
      final b = g.spawn('goblin', at: Vector2(170, 201))..face(Vector2(-1, 0));
      final far = g.spawn('slime', at: Vector2(140, 240));
      await settle(g);
      g.press(cast: true);
      await step(g, 0.8);
      expect(a.hp, lessThan(2), reason: '線上のスライム');
      expect(b.hp, lessThan(4), reason: '線上のゴブリン(盾を無視)');
      expect(far.hp, 2, reason: '線の外');
    });
  });

  testWidgets('勇者が倒れたら魔法使いに切り替わる。2 人とも倒れたら負け', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      await setup(t, g);
      expect(g.current, g.hero);
      g.hero.hurt(99);
      expect(g.hero.dying, isTrue);
      expect(g.current, g.mage);
      expect(g.mage.controlled, isTrue);
      expect(g.lost, isFalse);
      g.mage.hurt(99);
      expect(g.lost, isTrue);
      await step(g, 1.0);
      expect(g.hero.state, AState.die, reason: '倒れた絵のまま');
    });
  });

  testWidgets('Q で切り替え: 倒れた人には切り替わらない', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      g.swap();
      expect(g.current, g.mage);
      g.swap();
      expect(g.current, g.hero);
      g.mage.hp = 0; // 倒れた(切り替え先にならない)
      g.swap();
      expect(g.current, g.hero);
    });
  });

  testWidgets('レベルアップ: 経験値でレベルが上がり、最大 HP が伸びる', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      for (var i = 0; i < 12; i++) {
        final m = g.spawn('goblin', at: Vector2(10, 10));
        m.hurt(99);
        g.onMonsterDown(m);
        m.removeFromParent();
      }
      expect(g.level, greaterThan(1));
      expect(g.hero.maxHp, greaterThanOrEqualTo(8));
      g.onMonsterDown(g.spawn('troll', at: Vector2(10, 10)));
      g.onMonsterDown(g.spawn('troll', at: Vector2(10, 10)));
      expect(g.hero.maxHp, greaterThan(8), reason: 'Lv が上がると HP が伸びる');
    });
  });

  testWidgets('狼: 走ってきて光の縁で止まって唸り、飛びかかる', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      g.fire.power = 100;
      final w = g.spawn('wolf', at: g.fire.position + Vector2(200, 0));
      var sawRun = false, sawGrowl = false, sawPounce = false;
      for (var i = 0; i < 60 * 14; i++) {
        await step(g, 1 / 60);
        if (w.state == AState.run) sawRun = true;
        if (w.state == AState.idle && w.position.distanceTo(g.fire.position) > g.fire.lightRadius) sawGrowl = true;
        if (w.state == AState.attack) sawPounce = true;
        if (sawPounce) break;
      }
      expect(sawRun, isTrue, reason: '走る');
      expect(sawGrowl, isTrue, reason: '光の縁で唸る');
      expect(sawPounce, isTrue, reason: '飛びかかる');
    });
  });

  testWidgets('スライムが焚き火を削る', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      g.fire.power = 100;
      g.spawn('slime', at: g.fire.position + Vector2(40, 0));
      await step(g, 8);
      expect(g.fire.power, lessThan(100 - 3 + 1 - 4), reason: '火力が削られた(自然減も含む)');
    });
  });
}

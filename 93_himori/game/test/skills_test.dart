// 大技(回転斬り・灼熱)と、待機中の仲間は攻撃を受けない決まり(窓なし)。
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himori/defs.dart';

import 'helpers.dart';

void main() {
  testWidgets('待機中の仲間は殴られない・狙われない', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      g.fire.power = 100;
      // 操作は勇者。待機の魔法使いのすぐそばにコウモリ(人を狙う)を置く
      g.mage.position = Vector2(300, 200);
      g.hero.position = Vector2(100, 200);
      final bat = g.spawn('bat', at: Vector2(296, 200));
      final d0 = bat.position.distanceTo(g.hero.position);
      await settle(g);
      final hp0 = g.mage.hp;
      expect(g.mage.hurt(3), isFalse);
      expect(g.mage.hp, hp0, reason: '待機中は hurt を受け付けない');
      await step(g, 1.5);
      expect(g.mage.hp, hp0);
      expect(bat.position.distanceTo(g.hero.position), lessThan(d0 - 20), reason: 'コウモリは操作中の勇者へ向かう');
    });
  });

  testWidgets('回転斬り: 溜め → まわり全部を一掃 → 後隙で動けない', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      g.fire.power = 100;
      g.mage.position = g.fire.position + Vector2(26, 20);
      g.hero.position = Vector2(160, 200);
      final ms = [
        g.spawn('slime', at: Vector2(180, 200)),
        g.spawn('slime', at: Vector2(140, 200)),
        g.spawn('slime', at: Vector2(160, 180)),
        g.spawn('wolf', at: Vector2(160, 222)),
      ];
      for (final m in ms) {
        m.stun = 99; // 動かさず、範囲だけ確かめる
      }
      await settle(g);
      g.holdCast = true;
      g.press(cast: true);
      await step(g, 0.1);
      expect(g.hero.skilling, isTrue);
      expect(ms.every((m) => m.alive), isTrue, reason: '溜めの間はまだ斬れていない');
      await step(g, kSpinWind + 0.5);
      expect(g.hero.skillPhase, 0, reason: '溜め切っても、押している間は発動しない');
      expect(ms.every((m) => m.alive), isTrue);
      g.holdCast = false; // 離す
      await step(g, 0.1);
      expect(ms.every((m) => !m.alive), isTrue, reason: '離した瞬間に 4 体とも一掃');
      // 後隙: 動けない
      final p0 = g.hero.position.clone();
      g.hero.stun = 0;
      await step(g, 0.2);
      expect(g.hero.skilling, isTrue);
      expect(g.hero.position, p0);
      await step(g, kSpinAct + kSpinRecover + 0.4); // 当たりの止まり(ヒットストップ)の分も見込む
      expect(g.hero.skilling, isFalse);
    });
  });

  testWidgets('回転斬り: 溜め切る前に離すと中止(クールダウンなし)', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      g.fire.power = 100;
      g.hero.position = Vector2(160, 200);
      await settle(g);
      g.holdCast = true;
      g.press(cast: true);
      await step(g, 0.2);
      g.holdCast = false;
      await step(g, 0.1);
      expect(g.hero.skilling, isFalse);
      expect(g.hero.skillCdLeft, 0);
    });
  });

  testWidgets('溜めの最中に殴られると技が潰れる', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      g.fire.power = 100;
      g.hero.position = Vector2(160, 200);
      await settle(g);
      g.holdCast = true;
      g.press(cast: true);
      await step(g, 0.2);
      expect(g.hero.skilling, isTrue);
      g.hero.hurt(1);
      expect(g.hero.skilling, isFalse);
    });
  });

  testWidgets('灼熱: 前方の固まった敵をまとめて焼く', (t) async {
    final g = await boot(t, dark: false);
    await t.runAsync(() async {
      g.fire.power = 100;
      g.mage.magic = Magic.inferno;
      g.swap(); // 魔法使いを操作
      g.mage.position = Vector2(120, 200);
      g.mage.face(Vector2(1, 0));
      final c = g.mage.position + Vector2(kInfernoReach, 0);
      final ms = [
        g.spawn('slime', at: c + Vector2(10, 0)),
        g.spawn('slime', at: c + Vector2(-12, 8)),
        g.spawn('spirit', at: c + Vector2(0, -14)),
        g.spawn('slime', at: c + Vector2(90, 0)), // 範囲の外
      ];
      for (final m in ms) {
        m.stun = 99;
      }
      await settle(g);
      g.holdCast = true;
      g.press(cast: true);
      await step(g, kInfernoWind + 0.3);
      expect(ms.every((m) => m.alive), isTrue, reason: '溜め切っても、押している間は撃たない');
      g.holdCast = false;
      await step(g, 0.1);
      expect(ms.take(3).every((m) => !m.alive), isTrue, reason: '輪の中の 3 体');
      expect(ms.last.alive, isTrue, reason: '輪の外は無傷');
      expect(g.mage.skilling, isTrue, reason: '後隙');
      await step(g, kInfernoRecover + 0.5);
      expect(g.mage.skilling, isFalse);
    });
  });
}

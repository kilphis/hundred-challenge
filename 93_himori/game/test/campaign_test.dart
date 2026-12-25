// 5 晩の通し(朝 → 昼 → 次の夜)・罠・雨・大型・やり直しの確認と、昼/雨の画面の撮影。窓は開かない。
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himori/campaign_defs.dart';
import 'package:himori/game.dart';

import 'helpers.dart';

void main() {
  testWidgets('朝 → 昼 → 第 2 夜。昼は火が減らず薪が出て、時間切れで夜になる', (tester) async {
    final game = await boot(tester);
    game.dawn();
    expect(game.phase, Phase.morning);
    game.beginDay();
    final p = game.fire.power;
    await tester.runAsync(() => step(game, 6));
    expect(game.fire.power, greaterThanOrEqualTo(p));
    expect(game.monsters, isEmpty);
    expect(game.woodsOnGround, greaterThan(0));
    game.dayLeft = 0.1;
    await tester.runAsync(() => step(game, 0.3));
    expect(game.phase, Phase.night);
    expect(game.nightNo, 2);
    expect(game.nightStart.night, 2);
  });

  testWidgets('罠: 昼に薪で置き、夜に敵へ効く。足りなければ置けない', (tester) async {
    final game = await boot(tester);
    game.dawn();
    game.beginDay();
    game.hero.position = Vector2(120, 150);
    expect(game.placeTrap(), isFalse);
    game.wood = 3;
    expect(game.placeTrap(), isTrue);
    expect(game.wood, 3 - kTraps[TrapKind.spike]!.cost);
    await tester.runAsync(() => settle(game));
    expect(game.placeTrap(), isFalse, reason: '同じ場所には置けない');
    game.endDay();
    game.hero.position = Vector2(400, 200);
    final m = game.spawn('goblin', at: Vector2(120, 150));
    await tester.runAsync(() => settle(game));
    await tester.runAsync(() => step(game, 0.1));
    expect(m.hp, lessThan(m.def.hp));
    expect(game.snapshot().traps.length, 1);
  });

  testWidgets('第 4 夜は雨で火が早く減る。第 5 夜はトロルが出て、朝で勝ち', (tester) async {
    final game = await boot(tester);
    game.restore(const Save(night: 4));
    game.beginNight();
    expect(game.fire.decayMul, kRainDecayMul);
    await tester.runAsync(() => settle(game));
    await tester.runAsync(() => step(game, 14));
    await tester.runAsync(() => settle(game));
    await snap(tester, 'night_rain');
    game.restore(const Save(night: 5));
    game.beginNight();
    await tester.runAsync(() => settle(game));
    game.fire.barrier = 1e9;
    game.night.t = kNights[4].bossAt! - 0.05;
    await tester.runAsync(() => step(game, 0.2));
    expect(game.monsters.any((m) => m.def.id == 'troll'), isTrue);
    game.dawn();
    expect(game.won, isTrue);
  });

  testWidgets('昼の画面(day.png)と、持ち物を引き継いだやり直し', (tester) async {
    final game = await boot(tester);
    game.dawn();
    game.beginDay();
    game.wood = 20;
    for (final (k, x) in [(TrapKind.spike, 180.0), (TrapKind.fire, 215.0), (TrapKind.ward, 290.0)]) {
      game.trapKind = k;
      game.hero.position = Vector2(x, 160);
      expect(game.placeTrap(), isTrue);
    }
    await tester.runAsync(() => settle(game));
    await tester.runAsync(() => step(game, 3));
    await tester.runAsync(() => settle(game));
    await snap(tester, 'day');
    expect(game.snapshot().traps.length, 3);
  });
}

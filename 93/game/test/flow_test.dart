// ゲームの流れ(タイトル → 夜 → 夜明け/負け)・夜の台本・背景の当たりの確認。窓は開かない。
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himori/campaign_defs.dart';
import 'package:himori/fx.dart';
import 'package:himori/game.dart';
import 'package:himori/night_defs.dart';
import 'package:himori/party.dart';

import 'helpers.dart';

void main() {
  testWidgets('タイトル: 始めるまで火は減らず、敵も出ない。始めると夜が動く', (tester) async {
    final game = await boot(tester, autostart: false);
    final p0 = game.fire.power;
    await tester.runAsync(() => step(game, 6));
    expect(game.fire.power, p0, reason: 'タイトル中に火が減った');
    expect(game.monsters, isEmpty);
    game.start();
    await tester.runAsync(() => step(game, 6));
    expect(game.fire.power, lessThan(p0));
    expect(game.monsters, isNotEmpty, reason: '3 秒を過ぎたのに敵が出ない');
  });

  testWidgets('台本: 遠吠えのあとに狼の群れが出る', (tester) async {
    final game = await boot(tester);
    game.night.t = kNights[0].howlAt[0] - 0.1;
    game.fire.barrier = 1e9;
    await tester.runAsync(() => step(game, 0.3));
    expect(game.monsters.where((m) => m.isWolf), isEmpty, reason: '鳴いてすぐは出ない');
    await tester.runAsync(() => step(game, kHowlDelay + 0.5));
    await tester.runAsync(() => settle(game));
    expect(game.monsters.where((m) => m.isWolf).length, kNights[0].packSize);
  });

  testWidgets('台本: 光る木のそばに薪が出る(焚き火から離れた暗がり)', (tester) async {
    final game = await boot(tester);
    game.night.t = kWoodFirst - 0.1;
    await tester.runAsync(() => step(game, 0.3));
    await tester.runAsync(() => settle(game));
    final woods = game.world.children.whereType<WoodItem>().toList();
    expect(woods.length, 1);
    expect(woods.first.position.distanceTo(game.fire.position), greaterThan(kWoodMinFromFire - 10));
  });

  testWidgets('夜明け: 朝になり、残った敵は消える', (tester) async {
    final game = await boot(tester);
    game.spawn('slime', at: Vector2(100, 100));
    await tester.runAsync(() => settle(game));
    game.night.t = kNightSec - 0.05;
    await tester.runAsync(() => step(game, 0.2));
    expect(game.phase, Phase.morning);
    expect(game.won, isFalse);
    expect(game.lost, isFalse);
    await tester.runAsync(() => settle(game));
    expect(game.monsters, isEmpty);
    final p = game.fire.power;
    await tester.runAsync(() => step(game, 2));
    expect(game.fire.power, p, reason: '夜明け後に火が減った');
  });

  testWidgets('火が消えたら負け', (tester) async {
    final game = await boot(tester);
    game.fire.power = 0.2;
    await tester.runAsync(() => step(game, 1));
    expect(game.lost, isTrue);
    expect(game.won, isFalse);
  });

  testWidgets('背景 A: 茂みの当たりに入れない。上の縁(幹の根もと)より上には行けない', (tester) async {
    final game = await boot(tester);
    final solid = game.stage.props.first.solid.first;
    final inside = solid.$1.clone();
    final out = game.pushOut(inside, 5);
    expect(out.distanceTo(solid.$1), greaterThanOrEqualTo(solid.$2 + 5 - 0.01));
    game.hero.position = Vector2(300, 60);
    final up = PlayerInput()..move = Vector2(0, -1);
    for (var i = 0; i < 90; i++) {
      game.hero.drive(up, 1 / 60);
    }
    expect(game.hero.position.y, greaterThanOrEqualTo(game.stage.walkTop - 0.01));
  });

  testWidgets('薪: 待っている仲間が、火が弱ると薪をくべる', (tester) async {
    final game = await boot(tester);
    game.wood = 2;
    game.fire.power = 20;
    await tester.runAsync(() => step(game, 3));
    expect(game.wood, lessThan(2));
    expect(game.fire.power, greaterThan(20));
  });
}

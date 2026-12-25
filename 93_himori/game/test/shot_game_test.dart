// ゲームの流れの画面を PNG に撮る(shots/title.png・night.png)。窓は開かない。
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:himori/fx.dart';

import 'helpers.dart';

void main() {
  testWidgets('タイトル画面(title.png)', (tester) async {
    await boot(tester, autostart: false);
    await snap(tester, 'title');
  });

  testWidgets('夜の途中(night.png): 背景 A・敵・光る薪・HUD', (tester) async {
    final game = await boot(tester);
    game.fire.barrier = 1e9;
    await tester.runAsync(() => step(game, 26));
    game.world.add(WoodItem(game.fire.position + Vector2(-60, 40)));
    game.wood = 2;
    await tester.runAsync(() => settle(game));
    await tester.runAsync(() => step(game, 0.5));
    await snap(tester, 'night');
  });
}

import 'package:flame/game.dart';
import 'package:flutter/widgets.dart';

import 'game.dart';
import 'sfx.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  Sfx.on = true;
  runApp(const HimoriApp());
}

/// やり直しは新しいゲームを作り直す(タイトルは飛ばして、すぐ次の夜)。
class HimoriApp extends StatefulWidget {
  const HimoriApp({super.key});
  @override
  State<HimoriApp> createState() => _HimoriAppState();
}

class _HimoriAppState extends State<HimoriApp> {
  late HimoriGame game = _make(autostart: false);
  int round = 0;

  HimoriGame _make({required bool autostart, Save? save}) =>
      HimoriGame(autostart: autostart, onRestart: _restart, save: save);

  void _restart(Save? save) {
    Sfx.stopLoops();
    setState(() {
      round++;
      game = _make(autostart: true, save: save);
    });
  }

  @override
  Widget build(BuildContext context) => GameWidget(key: ValueKey(round), game: game, autofocus: true);
}

// day64 五度圏で作曲を手伝う。起動は `flutter run -d macos`。
import 'package:material_ui/material_ui.dart';

import 'circle_view.dart';
import 'defs.dart';
import 'panel.dart';
import 'prog_bar.dart';
import 'sound.dart';
import 'state.dart';

void main() => runApp(FifthsApp(AppState(PlayerSound())));

class FifthsApp extends StatelessWidget {
  final AppState st;
  final String? fontFamily; // 撮影(テスト)のときだけ読み込んだフォントを指定
  const FifthsApp(this.st, {super.key, this.fontFamily});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '五度圏で作曲',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        fontFamily: fontFamily,
        colorScheme: ColorScheme.fromSeed(seedColor: funcColor['T']!, brightness: Brightness.dark),
      ),
      home: Scaffold(
        body: ListenableBuilder(
          listenable: st,
          builder: (_, _) => Column(children: [
            Expanded(
              child: Row(children: [
                Expanded(
                  child: Padding(padding: const EdgeInsets.all(16), child: CircleView(st)),
                ),
                SizedBox(width: 390, child: Panel(st)),
              ]),
            ),
            ProgBar(st),
          ]),
        ),
      ),
    );
  }
}

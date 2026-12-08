// 画面の状態を1か所に持つ。変わったら notifyListeners で描き直す。
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'defs.dart';
import 'sound.dart';
import 'theory.dart';

class AppState extends ChangeNotifier {
  final Sound sound;
  AppState(this.sound);

  MusicKey key = const MusicKey(0, false);
  final prog = <Chord>[];
  int? selected; // 進行の中で選んでいるマス
  bool playing = false;
  int playIndex = -1;
  double tempo = tempoDefault;

  final _watch = Stopwatch();
  Timer? _timer;

  double get secPerChord => 60 / tempo * beatsPerChord;

  /// 候補を出すもとのコード(選んだマス、無ければ最後のコード)。
  Chord? get focus =>
      selected != null ? prog[selected!] : (prog.isEmpty ? null : prog.last);

  List<Candidate> get cands => focus == null ? const [] : candidates(key, focus!);

  void setKey(MusicKey k) {
    key = k;
    notifyListeners();
  }

  void tapChord(Chord c) {
    sound.chord(c);
    if (prog.length < maxSlots) {
      if (selected != null) {
        prog.insert(selected! + 1, c);
        selected = selected! + 1;
      } else {
        prog.add(c);
      }
      _restart();
    }
    notifyListeners();
  }

  void tapSlot(int i) {
    selected = selected == i ? null : i;
    if (selected != null) sound.chord(prog[i]);
    notifyListeners();
  }

  void removeSlot(int i) {
    prog.removeAt(i);
    if (selected != null && selected! >= prog.length) {
      selected = prog.isEmpty ? null : prog.length - 1;
    }
    if (prog.isEmpty) stop();
    _restart();
    notifyListeners();
  }

  void clear() {
    prog.clear();
    selected = null;
    stop();
    notifyListeners();
  }

  void setTempo(double v) {
    tempo = v;
    notifyListeners();
  }

  void tempoDone() => _restart();

  void togglePlay() => playing ? stop() : play();

  Future<void> play() async {
    if (prog.isEmpty) return;
    playing = true;
    await sound.loop(prog, secPerChord);
    _watch
      ..reset()
      ..start();
    _timer ??= Timer.periodic(const Duration(milliseconds: 40), (_) => _tick());
    notifyListeners();
  }

  void stop() {
    playing = false;
    playIndex = -1;
    _timer?.cancel();
    _timer = null;
    _watch.stop();
    sound.stop();
    notifyListeners();
  }

  void _restart() {
    if (playing) play();
  }

  void _tick() {
    if (prog.isEmpty) return;
    final i = (_watch.elapsedMilliseconds / 1000 / secPerChord).floor() % prog.length;
    if (i != playIndex) {
      playIndex = i;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

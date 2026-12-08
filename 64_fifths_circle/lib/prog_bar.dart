// 下の欄: 並べた進行・再生・テンポ。
import 'package:material_ui/material_ui.dart';

import 'defs.dart';
import 'state.dart';

class ProgBar extends StatelessWidget {
  final AppState st;
  const ProgBar(this.st, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: panelBg,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _btn(st.playing ? '■ 止める' : '▶ ループ再生', st.togglePlay, strong: true),
          const SizedBox(width: 10),
          _btn('全部消す', st.clear),
          const SizedBox(width: 24),
          Text('テンポ ${st.tempo.round()}', style: const TextStyle(color: ink, fontSize: 13)),
          SizedBox(
            width: 220,
            child: Slider(
              value: st.tempo,
              min: tempoMin,
              max: tempoMax,
              onChanged: st.setTempo,
              onChangeEnd: (_) => st.tempoDone(),
            ),
          ),
          const Spacer(),
          Text(
              st.selected == null
                  ? '円をクリック → 鳴らして最後に足す'
                  : '選んだマスの後ろに入ります(もう一度押すと解除)',
              style: const TextStyle(color: inkDim, fontSize: 12)),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: 64,
          child: st.prog.isEmpty
              ? const Align(
                  alignment: Alignment.centerLeft,
                  child: Text('まだコードがありません',
                      style: TextStyle(color: inkDim, fontSize: 13)))
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: st.prog.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 6),
                  itemBuilder: (_, i) => _slot(i),
                ),
        ),
      ]),
    );
  }

  Widget _slot(int i) {
    final c = st.prog[i];
    final fn = st.key.function(c);
    final col = fn == null ? cellBase : funcColor[fn]!;
    final playing = i == st.playIndex;
    final sel = i == st.selected;
    return Stack(children: [
      InkWell(
        onTap: () => st.tapSlot(i),
        child: Container(
          width: 72,
          decoration: BoxDecoration(
            color: playing ? Color.lerp(col, Colors.white, 0.45) : col,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: sel ? Colors.white : Colors.transparent, width: 2.5),
          ),
          alignment: Alignment.center,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(c.name, style: const TextStyle(color: ink, fontSize: 17, fontWeight: FontWeight.w700)),
            Text(st.key.roman(c) ?? '調の外',
                style: TextStyle(color: ink.withValues(alpha: 0.8), fontSize: 11)),
          ]),
        ),
      ),
      Positioned(
        right: 2,
        top: 0,
        child: InkWell(
          onTap: () => st.removeSlot(i),
          child: const Padding(
            padding: EdgeInsets.all(3),
            child: Text('×', style: TextStyle(color: ink, fontSize: 13)),
          ),
        ),
      ),
    ]);
  }

  Widget _btn(String s, VoidCallback f, {bool strong = false}) => InkWell(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: strong ? ink : Colors.transparent,
            border: Border.all(color: strong ? ink : cellLine),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(s,
              style: TextStyle(color: strong ? bg : ink, fontSize: 13, fontWeight: FontWeight.w600)),
        ),
      );
}

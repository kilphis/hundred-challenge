// 右の欄: 調を選ぶ・この調の7つのコード・次の候補。
import 'package:material_ui/material_ui.dart';

import 'defs.dart';
import 'state.dart';
import 'theory.dart';

class Panel extends StatelessWidget {
  final AppState st;
  const Panel(this.st, {super.key});

  @override
  Widget build(BuildContext context) {
    final key = st.key;
    final focus = st.focus;
    return Container(
      color: panelBg,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: ListView(children: [
        _h('調'),
        Row(children: [
          _toggle('長調', !key.minor, () => st.setKey(MusicKey(key.pos, false))),
          const SizedBox(width: 8),
          _toggle('短調', key.minor, () => st.setKey(MusicKey(key.pos, true))),
        ]),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (var p = 0; p < 12; p++)
            _chip(key.minor ? minorNames[p] : majorNames[p], p == key.pos,
                () => st.setKey(MusicKey(p, key.minor))),
        ]),
        const SizedBox(height: 22),
        _h('この調で使える7つ(円の上で隣どうしの扇形)'),
        for (final c in key.diatonic.toList()..sort(_byDegree(key)))
          _row(c, key, leading: key.roman(c)!, onTap: () => st.tapChord(c)),
        const SizedBox(height: 22),
        _h(focus == null ? '次の候補' : '次の候補(いま: ${focus.name})'),
        if (focus == null)
          const Text('円のコードを1つクリックすると、そこから進みやすいコードを出します。',
              style: TextStyle(color: inkDim, fontSize: 13, height: 1.6)),
        for (final (i, x) in st.cands.take(topN).indexed)
          _row(x.chord, key,
              leading: '${i + 1}',
              sub: x.reasons.join('・'),
              hi: true,
              onTap: () => st.tapChord(x.chord)),
        const SizedBox(height: 22),
        _h('色'),
        for (final f in ['T', 'SD', 'D'])
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(children: [
              Container(width: 14, height: 14, color: funcColor[f]),
              const SizedBox(width: 8),
              Text('$f  ${funcName[f]}', style: const TextStyle(color: ink, fontSize: 13)),
            ]),
          ),
        const SizedBox(height: 6),
        Text(ringNames.join(' / '), style: const TextStyle(color: inkDim, fontSize: 12)),
      ]),
    );
  }

  static int Function(Chord, Chord) _byDegree(MusicKey k) =>
      (a, b) => mod12(a.root - k.tonic.root).compareTo(mod12(b.root - k.tonic.root));

  Widget _h(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(s, style: const TextStyle(color: inkDim, fontSize: 12, letterSpacing: 1.2)),
      );

  Widget _toggle(String s, bool on, VoidCallback f) => InkWell(
        onTap: f,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          decoration: BoxDecoration(
            color: on ? ink : Colors.transparent,
            border: Border.all(color: on ? ink : cellLine),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(s, style: TextStyle(color: on ? bg : ink, fontSize: 14, fontWeight: FontWeight.w600)),
        ),
      );

  Widget _chip(String s, bool on, VoidCallback f) => InkWell(
        onTap: f,
        child: Container(
          width: 52,
          padding: const EdgeInsets.symmetric(vertical: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? const Color(0xFF3B4252) : Colors.transparent,
            border: Border.all(color: on ? ink : cellLine),
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(s, style: const TextStyle(color: ink, fontSize: 13)),
        ),
      );

  Widget _row(Chord c, MusicKey key,
      {required String leading, String? sub, bool hi = false, required VoidCallback onTap}) {
    final fn = key.function(c);
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: hi ? const Color(0x22FFE27A) : Colors.transparent,
          border: Border(left: BorderSide(color: fn == null ? cellLine : funcColor[fn]!, width: 4)),
        ),
        child: Row(children: [
          SizedBox(
              width: 40,
              child: Text(leading,
                  style: TextStyle(
                      color: hi ? const Color(0xFFFFE27A) : inkDim,
                      fontSize: 14,
                      fontWeight: FontWeight.w700))),
          SizedBox(
              width: 58,
              child: Text(c.name,
                  style: const TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w600))),
          Expanded(
            child: Text(sub ?? (fn == null ? '' : funcName[fn]!),
                style: const TextStyle(color: inkDim, fontSize: 12, height: 1.4)),
          ),
          if (hi) Text(key.roman(c) ?? '', style: const TextStyle(color: inkDim, fontSize: 12)),
        ]),
      ),
    );
  }
}

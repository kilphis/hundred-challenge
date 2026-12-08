// 五度圏の円。3つの輪 × 12 のマス。クリックでコードを鳴らして進行に足す。
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'defs.dart';
import 'state.dart';
import 'theory.dart';

class CircleView extends StatefulWidget {
  final AppState st;
  const CircleView(this.st, {super.key});
  @override
  State<CircleView> createState() => _CircleViewState();
}

class _CircleViewState extends State<CircleView> {
  Chord? hover;

  /// 画面の点 → どのマスか。
  Chord? _hit(Offset p, Size s) {
    final c = s.center(Offset.zero);
    final r = min(s.width, s.height) / 2 * 0.9;
    final d = (p - c).distance / r;
    // 上が 0、時計回りに増える角度(度)
    final ang = (atan2(p.dy - c.dy, p.dx - c.dx) * 180 / pi + 90 + 15 + 360) % 360;
    final pos = (ang ~/ 30) % 12;
    for (var i = 0; i < 3; i++) {
      if (d >= ringRadii[i][0] && d < ringRadii[i][1]) return Chord(Ring.values[i], pos);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (ctx, box) {
      final size = Size(box.maxWidth, box.maxHeight);
      return MouseRegion(
        cursor: hover == null ? MouseCursor.defer : SystemMouseCursors.click,
        onHover: (e) {
          final h = _hit(e.localPosition, size);
          if (h != hover) setState(() => hover = h);
        },
        onExit: (_) => setState(() => hover = null),
        child: GestureDetector(
          onTapUp: (e) {
            final h = _hit(e.localPosition, size);
            if (h != null) widget.st.tapChord(h);
          },
          child: CustomPaint(
              size: size,
              painter: _Painter(widget.st, hover, DefaultTextStyle.of(ctx).style.fontFamily)),
        ),
      );
    });
  }
}

class _Painter extends CustomPainter {
  final AppState st;
  final Chord? hover;
  final String? font;
  _Painter(this.st, this.hover, this.font);

  @override
  void paint(Canvas cv, Size s) {
    final c = s.center(Offset.zero);
    final r = min(s.width, s.height) / 2 * 0.9;
    final key = st.key;
    final cands = st.cands;
    final rank = {for (var i = 0; i < cands.length; i++) cands[i].chord: i};
    final score = {for (final x in cands) x.chord: x.score};
    final playing = st.playIndex >= 0 && st.playIndex < st.prog.length
        ? st.prog[st.playIndex]
        : null;

    for (final ring in Ring.values) {
      final rr = ringRadii[ring.index];
      for (var p = 0; p < 12; p++) {
        final ch = Chord(ring, p);
        final a0 = (-90 - 15 + 30 * p) * pi / 180;
        const sw = 30 * pi / 180;
        final path = Path()
          ..arcTo(Rect.fromCircle(center: c, radius: r * rr[1]), a0, sw, true)
          ..arcTo(Rect.fromCircle(center: c, radius: r * rr[0]), a0 + sw, -sw, false)
          ..close();
        final fn = key.function(ch);
        var fill = fn == null ? cellBase : funcColor[fn]!;
        // 候補は明るさで、候補でない調の中のマスは少し沈める
        if (fn != null && cands.isNotEmpty && ch != st.focus) {
          fill = Color.lerp(cellBase, fill, 0.35 + 0.65 * (score[ch] ?? 0))!;
        }
        cv.drawPath(path, Paint()..color = fill);
        if (ch == playing) cv.drawPath(path, Paint()..color = Colors.white.withValues(alpha: 0.45));
        if (ch == hover) cv.drawPath(path, Paint()..color = Colors.white.withValues(alpha: 0.15));
        cv.drawPath(path, Paint()
          ..color = cellLine
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5);

        final mid = a0 + sw / 2;
        final rm = r * (rr[0] + rr[1]) / 2;
        final at = c + Offset(cos(mid), sin(mid)) * rm;
        final big = ring == Ring.major;
        _text(cv, ch.name, at - Offset(0, fn == null ? 0 : (big ? 9 : 7)),
            big ? 22 : (ring == Ring.minor ? 16 : 13),
            fn == null ? inkDim : ink, FontWeight.w600);
        final ro = key.roman(ch);
        if (ro != null) _text(cv, ro, at + Offset(0, big ? 13 : 10), big ? 13 : 11, ink.withValues(alpha: 0.8));

        // 印: 主和音=二重の白枠、いまのコード=白枠、候補の上位=番号
        if (ch == key.tonic) _outline(cv, path, Colors.white, 4);
        if (ch == st.focus) _outline(cv, path, Colors.white, 2.5);
        final k = rank[ch];
        if (k != null && k < topN) {
          _outline(cv, path, const Color(0xFFFFE27A), 3);
          final b = c + Offset(cos(mid), sin(mid)) * (r * rr[1] - 13);
          cv.drawCircle(b, 10, Paint()..color = const Color(0xFFFFE27A));
          _text(cv, '${k + 1}', b, 13, bg, FontWeight.w800);
        }
      }
    }

    // 真ん中: 調の名前
    _text(cv, key.name, c - const Offset(0, 8), 17, ink, FontWeight.w700);
    _text(cv, '主和音は白い二重枠', c + const Offset(0, 14), 11, inkDim);
    // 外側: 回る向き
    final top = c - Offset(0, r * 1.06);
    _text(cv, '← ♭が増える(反時計回り)', top + Offset(-r * 0.42, 0), 12, inkDim);
    _text(cv, '(時計回り) ♯が増える →', top + Offset(r * 0.42, 0), 12, inkDim);
  }

  void _outline(Canvas cv, Path p, Color col, double w) => cv.drawPath(
      p,
      Paint()
        ..color = col
        ..style = PaintingStyle.stroke
        ..strokeWidth = w);

  void _text(Canvas cv, String s, Offset center, double size, Color col,
      [FontWeight w = FontWeight.w400]) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: font, fontSize: size, color: col, fontWeight: w)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(cv, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_Painter o) => true;
}

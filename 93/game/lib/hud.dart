// 画面の隅の表示(仮想 320×180 の座標)。パーティの顔と体力・レベル・薪・魔法・火力・夜明けまでの時間・メッセージ。
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/text.dart';

import 'anim_bank.dart';
import 'campaign_defs.dart';
import 'defs.dart';
import 'fx.dart';
import 'game.dart';
import 'overlay.dart';
import 'party.dart' show Role;

const _warm = Color(0xFFFFF3C4);

/// 文字(Plemol)。影つきで描く。size は仮想 px(4 倍で出る)。
class HudText {
  final Map<String, TextPaint> _cache = {};

  TextPaint _paint(double size, Color color) => _cache.putIfAbsent(
      '$size${color.toARGB32()}',
      () => TextPaint(style: TextStyle(fontSize: size, color: color, fontFamily: 'Plemol', height: 1.1)));

  void draw(Canvas c, String text, double x, double y,
      {double size = 8, Color color = _warm, Anchor anchor = Anchor.topLeft, bool shadow = true}) {
    if (shadow) _paint(size, const Color(0xCC05060F)).render(c, text, Vector2(x + 0.7, y + 0.7), anchor: anchor);
    _paint(size, color).render(c, text, Vector2(x, y), anchor: anchor);
  }
}

class Hud extends PositionComponent {
  Hud(this.game) : super(position: Vector2.zero(), size: Vector2(kViewW, kViewH)) {
    priority = 30000;
  }
  final HimoriGame game;
  final Map<String, Image> _img = {};
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;
  final HudText _text = HudText();
  late final ScreenOverlay _overlay = ScreenOverlay(game, _text);
  double _t = 0;

  @override
  Future<void> onLoad() async {
    for (final n in [
      'ui_face_hero', 'ui_face_mage', 'ui_heart', 'ui_heart_empty', 'ui_star', 'ui_wood', 'ui_fire',
      'ui_m_barrier', 'ui_m_beam', 'ui_m_heal', 'ui_swap',
    ]) {
      _img[n] = await Flame.images.load('$kSpriteDir$n.png');
    }
  }

  @override
  void update(double dt) => _t += dt;

  void _icon(Canvas c, String n, double x, double y, {double a = 1}) {
    final i = _img[n];
    if (i == null) return;
    _paint.color = Color.fromRGBO(255, 255, 255, a);
    c.drawImage(i, Offset(x, y), _paint);
  }

  @override
  void render(Canvas canvas) {
    if (!game.isLoaded) return;
    if (game.started) _status(canvas);
    _overlay.render(canvas);
  }

  void _status(Canvas canvas) {
    // パーティ: 顔 + ハート。操作中は明るく、待機は薄く。
    for (var i = 0; i < game.party.length; i++) {
      final m = game.party[i];
      final y = 4.0 + i * 20;
      final on = i == game.active;
      _icon(canvas, i == 0 ? 'ui_face_hero' : 'ui_face_mage', 4, y, a: m.alive ? (on ? 1 : 0.55) : 0.25);
      for (var h = 0; h < m.maxHp; h++) {
        _icon(canvas, h < m.hp ? 'ui_heart' : 'ui_heart_empty', 20 + (h % 8) * 7.0, y + (h ~/ 8) * 7.0);
      }
    }
    _icon(canvas, 'ui_star', 4, 46);
    _text.draw(canvas, 'Lv${game.level}  ${game.exp}/${expToNext(game.level)}', 21, 48, size: 7);
    _icon(canvas, 'ui_wood', 4, 58);
    _text.draw(canvas, '×${game.wood}', 21, 60, size: 7);
    // 灼熱の絵はまだ無いので、光線の絵に字を添える
    final mg = game.mage.magic;
    _icon(canvas, mg == Magic.inferno ? 'ui_m_beam' : 'ui_m_${mg.name}', 4, 70, a: 0.9);
    _text.draw(canvas, mg == Magic.inferno ? '灼熱(K 長押し)  E でえらぶ' : 'E でえらぶ', 21, 73, size: 5.5, color: const Color(0xAAFFF3C4));
    final cur = game.current;
    final ready = cur.skillCdLeft <= 0 ? 'K 長押しで回転斬り' : '';
    if (cur.role == Role.hero && game.playing && !cur.skilling) {
      _text.draw(canvas, ready.isEmpty ? '回転斬り あと${cur.skillCdLeft.ceil()}' : ready, 4, 84,
          size: 5.5, color: ready == 'K 長押しで回転斬り' ? const Color(0xFFFFD25A) : const Color(0x88FFF3C4));
    }

    // 火力バー(右上)と夜明けまでの時間
    _icon(canvas, 'ui_fire', kViewW - 84, 4);
    final p = game.fire.power / kFireMax;
    canvas.drawRect(Rect.fromLTWH(kViewW - 68, 7, 60, 5), Paint()..color = const Color(0xFF161B2F));
    canvas.drawRect(Rect.fromLTWH(kViewW - 68, 7, 60 * p, 5),
        Paint()..color = Color.lerp(const Color(0xFFD95A2B), const Color(0xFFFFD25A), p)!);
    final low = p < 0.2 && (_t * 4).floor().isEven;
    if (low) canvas.drawRect(Rect.fromLTWH(kViewW - 69, 6, 62, 7), Paint()..color = const Color(0x55FF4030));
    final n = game.night;
    canvas.drawRect(Rect.fromLTWH(kViewW - 68, 17, 60, 3), Paint()..color = const Color(0xFF161B2F));
    final day = game.phase == Phase.day;
    final prog = day ? 1 - game.dayLeft / kDaySec : n.progress;
    canvas.drawRect(Rect.fromLTWH(kViewW - 68, 17, 60 * prog.clamp(0, 1), 3),
        Paint()..color = day ? const Color(0xFFFFD25A) : const Color(0xFF8FB8FF));
    _text.draw(canvas, day ? '昼 あと ${game.dayLeft.ceil()}' : '第${game.nightNo}夜  夜明けまで ${n.left.ceil()}', kViewW - 8, 22,
        size: 6.5, anchor: Anchor.topRight);
    if (day && game.playing) {
      final d = kTraps[game.trapKind]!;
      _text.draw(canvas, 'F: ${d.name} を置く(薪 ${d.cost})  G: 罠えらび  Enter: 夜にする  ${game.traps.length}/$kMaxTraps',
          kViewW / 2, kViewH - 4, size: 6.5, anchor: Anchor.bottomCenter);
    }

    _wood(canvas);
    if (game.bannerT > 0 && game.banner.isNotEmpty) {
      final a = (game.bannerT.clamp(0, 0.6) / 0.6).toDouble();
      _text.draw(canvas, game.banner, kViewW / 2, 30,
          size: 9, color: Color.fromRGBO(255, 243, 196, a), anchor: Anchor.topCenter);
    }
    if (game.levelUpT > 0) {
      _text.draw(canvas, 'LEVEL UP!', kViewW / 2, 46, size: 10, color: const Color(0xFFFFD25A), anchor: Anchor.topCenter);
    }
    if (n.t < 14 && game.playing && game.phase == Phase.night && game.nightNo == 1) {
      _text.draw(canvas, '薪は 暗がりの 光る木から。Space で 焚き火へ', kViewW / 2, kViewH - 12,
          size: 6.5, anchor: Anchor.bottomCenter);
    }
  }

  /// 画面の外の薪は、縁に矢印で知らせる。
  void _wood(Canvas canvas) {
    final cam = game.camera.viewfinder.position;
    final pulse = 0.55 + 0.35 * math.sin(_t * 6);
    for (final w in game.world.children.whereType<WoodItem>()) {
      final s = w.position - cam + Vector2(kViewW / 2, kViewH / 2);
      if (s.x > 6 && s.x < kViewW - 6 && s.y > 6 && s.y < kViewH - 6) continue;
      final c = Vector2(kViewW / 2, kViewH / 2);
      final d = s - c;
      final k = math.min((kViewW / 2 - 9) / d.x.abs().clamp(1e-3, 1e9), (kViewH / 2 - 9) / d.y.abs().clamp(1e-3, 1e9));
      final p = c + d * k;
      final dir = d.normalized();
      final path = Path()
        ..moveTo(p.x + dir.x * 5, p.y + dir.y * 5)
        ..lineTo(p.x - dir.x * 3 - dir.y * 4, p.y - dir.y * 3 + dir.x * 4)
        ..lineTo(p.x - dir.x * 3 + dir.y * 4, p.y - dir.y * 3 - dir.x * 4)
        ..close();
      canvas.drawPath(path, Paint()..color = Color.fromRGBO(255, 190, 90, pulse));
    }
  }
}

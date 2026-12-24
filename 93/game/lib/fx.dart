// 単発のエフェクト(当たり火花・斬撃・光線・薪の落とし物)。asset1204 の fx を game/assets/fx/ にコピーして使う。
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/sprite.dart';

import 'anim_bank.dart';
import 'party.dart';

/// 使う fx の名前(game の onLoad で先に読む)。
const List<String> kFxNames = [
  'campfire', 'flame_s', 'flame_l', 'ember_rise', 'smoke_puff', 'glint', 'star_burst', 'poof', 'heal',
  'shield_bubble', 'magic_circle', 'impact_ring', 'hit_spark_s', 'hit_spark_l', 'block_spark', 'crit_star',
  'slash_h', 'slash_v', 'slash_d', 'dust_puff', 'shine_ring', 'rain_hit', 'ripple', 'splash', 'steam_rise',
];

/// 1 回だけ再生して消えるエフェクト。位置 = 絵の中心(anchor が中央)。
class FxOnce extends PositionComponent {
  FxOnce(String name, Vector2 at, {double scale = 1, bool flipX = false, double rotation = 0, double above = 0})
      : _name = name,
        _flip = flipX,
        super(position: at, anchor: Anchor.center, scale: Vector2.all(scale), angle: rotation) {
    priority = 20000;
    _above = above;
  }
  final String _name;
  final bool _flip;
  double _above = 0;
  SpriteAnimationTicker? _ticker;
  AnimClip? _clip;
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;

  @override
  void onMount() {
    super.onMount();
    _clip = AnimBank.peek(_name, dir: kFxDir);
    if (_clip == null) {
      removeFromParent();
      return;
    }
    size = Vector2(_clip!.w, _clip!.h);
    final a = _clip!.animation.clone()..loop = false;
    _ticker = a.createTicker()..onComplete = removeFromParent;
    position.y -= _above;
  }

  @override
  void update(double dt) {
    super.update(dt);
    _ticker?.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final t = _ticker, c = _clip;
    if (t == null || c == null) return;
    if (_flip) {
      canvas.translate(c.w, 0);
      canvas.scale(-1, 1);
    }
    t.getSprite().render(canvas, size: Vector2(c.w, c.h), overridePaint: _paint);
  }
}

/// 光線(魔法)。始点から向きへ長さ len の光る帯を、短い間だけ出す。
class BeamFx extends PositionComponent {
  BeamFx(Vector2 from, this.dir, this.len, {this.life = 0.22})
      : super(position: from, anchor: Anchor.topLeft, size: Vector2.zero()) {
    priority = 19000;
  }
  final Vector2 dir;
  final double len, life;
  double _t = 0;

  @override
  void update(double dt) {
    _t += dt;
    if (_t >= life) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final k = 1 - _t / life;
    canvas.save();
    canvas.rotate(math.atan2(dir.y, dir.x));
    final w = 5.0 * k + 1;
    final glow = Paint()..color = Color.fromRGBO(120, 230, 255, 0.35 * k);
    final core = Paint()..color = Color.fromRGBO(235, 255, 255, 0.95 * k);
    canvas.drawRect(Rect.fromLTWH(0, -w * 1.6, len, w * 3.2), glow);
    canvas.drawRect(Rect.fromLTWH(0, -w * 0.5, len, w), core);
    canvas.restore();
  }
}

/// 地面に落ちている薪(拾うと持ち物が増える)。絵は item_wood_glow(2 コマ)。
class WoodItem extends PositionComponent {
  WoodItem(Vector2 at) : super(position: at, anchor: Anchor.topLeft, size: Vector2.zero()) {
    priority = 16000; // 光の層(15000)の上 = 暗がりでも光って見える
  }
  SpriteAnimationTicker? _ticker;
  AnimClip? _clip;
  double _t = 0;
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;

  @override
  void onMount() {
    super.onMount();
    _clip = AnimBank.peek('item_wood_glow');
    _ticker = _clip?.animation.createTicker();
  }

  @override
  void update(double dt) {
    _t += dt;
    _ticker?.update(dt);
  }

  @override
  void render(Canvas canvas) {
    final c = _clip, t = _ticker;
    if (c == null || t == null) return;
    final bob = math.sin(_t * 4) * 1.5;
    // ぼんやりした光の輪(加算合成)。遠くからでも見つけやすい
    final a = 0.22 + 0.1 * math.sin(_t * 5);
    final r = 13.0 + math.sin(_t * 3);
    canvas.drawCircle(
        Offset(0, -4 + bob),
        r,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = Gradient.radial(Offset(0, -4 + bob), r, [Color.fromRGBO(255, 190, 90, a), const Color(0x00FFBE5A)]));
    t.getSprite().render(canvas,
        position: Vector2(-c.w / 2, -c.h + 2 + bob), size: Vector2(c.w, c.h), overridePaint: _paint);
  }
}

/// 大技の溜めの間、地面に出る範囲の輪。輪の中が溜まるほど満ちていく。
/// 光の層(15000)の上に描くので、暗がりでも見える。
class SkillTelegraph extends PositionComponent {
  SkillTelegraph(this.m) : super(position: Vector2.zero(), anchor: Anchor.topLeft, size: Vector2.zero()) {
    priority = 15500;
  }
  final PartyMember m;
  double _t = 0;

  @override
  void update(double dt) {
    _t += dt;
    if (!m.skilling || m.skillPhase > 0) removeFromParent();
  }

  @override
  void render(Canvas canvas) {
    final f = m.windFrac.clamp(0.0, 1.0);
    final c = (m.skill == Skill.spin ? m.position : m.skillAt).toOffset();
    final r = m.skillRadius;
    final pulse = 0.6 + 0.4 * math.sin(_t * 24);
    // 満ちていく中身
    canvas.drawCircle(
        c,
        r * f,
        Paint()
          ..blendMode = BlendMode.plus
          ..color = Color.fromRGBO(255, 110, 40, 0.18 + 0.22 * f));
    // 外周(範囲の目安。近づくほど濃く点滅)
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Color.fromRGBO(255, 200, 90, (0.35 + 0.5 * f) * pulse));
  }
}

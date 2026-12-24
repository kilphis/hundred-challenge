// 焚き火(火力)と光の層。火力の段で、火の絵・光の大きさが変わる(design.md の表)。
// 地面は scenery.dart。
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/sprite.dart';
import 'package:flame/flame.dart';

import 'anim_bank.dart';
import 'campaign_defs.dart';
import 'defs.dart';
import 'game.dart';
import 'traps.dart';

/// ずっと動く火の絵 1 つ。bottom = 絵の中で炎の根もとの行(px)。
class _Loop {
  _Loop(this.clip, this.bottom) : ticker = clip.animation.createTicker();
  final AnimClip clip;
  final double bottom;
  final SpriteAnimationTicker ticker;
}

/// 火力 0〜100。光の半径は段で決まる。結界が張られているあいだは火が削られない。
class Campfire extends PositionComponent {
  Campfire(Vector2 at) : super(position: at, anchor: Anchor.topLeft, size: Vector2.zero()) {
    priority = 5000;
  }

  double power = kFireStart;
  double barrier = 0;
  /// 減り方の倍率(雨の夜)。
  double decayMul = 1;
  /// true のあいだは火力が減らない(タイトル・結果の画面)。
  bool frozen = false;
  double _t = 0;
  final Map<String, _Loop> _fx = {};
  Sprite? _base, _embers;
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;
  final Paint _plus = Paint()
    ..filterQuality = FilterQuality.none
    ..blendMode = BlendMode.plus;
  final Paint _barrierPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  /// 炎の根もとの行(絵の上から数えた px)。asset1204 の fx の不透明範囲から。
  static const Map<String, double> _bottom = {'campfire': 37, 'flame_s': 23, 'flame_l': 47, 'ember_rise': 39};

  bool get out => power <= 0;

  /// 光の半径(px)。段の値に、揺らぎを少し足す。
  double get lightRadius => baseRadius + math.sin(_t * 9) * 1.5 + math.sin(_t * 23) * 0.8;
  double get baseRadius {
    var r = kLightSteps.first.$2;
    for (final (p, rad) in kLightSteps) {
      if (power >= p) r = rad;
    }
    return r;
  }

  bool get scares => power >= kScareFire;

  /// 火が削られる。結界中は無効。
  void hurtFire(double v) {
    if (barrier > 0) return;
    power = math.max(0, power - v);
  }

  void feed(double v) => power = math.min(kFireMax, power + v);

  @override
  Future<void> onLoad() async {
    _base = Sprite(await Flame.images.load('${kSpriteDir}campbase_unlit.png'));
    _embers = Sprite(await Flame.images.load('${kSpriteDir}campbase_embers.png'));
    for (final e in _bottom.entries) {
      final c = AnimBank.peek(e.key, dir: kFxDir);
      if (c != null) _fx[e.key] = _Loop(c, e.value);
    }
  }

  @override
  void update(double dt) {
    _t += dt;
    if (!frozen) power = math.max(0, power - kFireDecayPerSec * decayMul * dt);
    if (barrier > 0) barrier = math.max(0, barrier - dt);
    for (final f in _fx.values) {
      f.ticker.update(dt);
    }
  }

  /// 炎の根もとを (0, -3) に合わせて重ねる。火・火の粉は加算合成。
  void _flame(Canvas canvas, String name, double scale, {double dy = -3}) {
    final f = _fx[name];
    if (f == null) return;
    canvas.save();
    canvas.translate(0, dy);
    canvas.scale(scale, scale);
    f.ticker.getSprite().render(canvas,
        position: Vector2(-f.clip.w / 2, -f.bottom), size: Vector2(f.clip.w, f.clip.h), overridePaint: _plus);
    canvas.restore();
  }

  @override
  void render(Canvas canvas) {
    final dying = power < 15;
    final b = dying ? _embers : _base;
    if (b != null) {
      // 台の足元(下から 3 マス上)を位置に合わせる
      b.render(canvas, position: Vector2(-b.srcSize.x / 2, -b.srcSize.y + 3), overridePaint: _paint);
    }
    if (power > 0) {
      if (power >= kScareFire) {
        // 75〜: 大きな炎 + 火の粉
        _flame(canvas, 'campfire', 1.0);
        _flame(canvas, 'flame_l', 0.62 + (power - kScareFire) / 25 * 0.2);
        _flame(canvas, 'ember_rise', 1.0, dy: -6);
      } else if (power >= 40) {
        _flame(canvas, 'campfire', 0.8 + (power - 40) / 35 * 0.2);
      } else if (power >= 15) {
        _flame(canvas, 'flame_s', 0.9 + (power - 15) / 25 * 0.5);
      } else {
        _flame(canvas, 'ember_rise', 0.75, dy: -4); // もう消える: 熾火の赤い粒だけ
      }
    }
    if (barrier > 0) {
      final a = (barrier.clamp(0, 1)).toDouble();
      _barrierPaint.color = Color.fromRGBO(140, 220, 255, 0.8 * a);
      canvas.drawOval(Rect.fromCenter(center: const Offset(0, -10), width: 56, height: 44), _barrierPaint);
    }
  }
}

/// 夜の暗がり。焚き火と操作中の人のまわりだけ丸く明るい。
class LightLayer extends PositionComponent {
  LightLayer(this.fire, this.followWho, this.game)
      : super(position: Vector2.zero(), size: Vector2(kWorldW, kWorldH)) {
    priority = 15000;
  }
  final Campfire fire;
  final Vector2 Function() followWho;
  final HimoriGame game;

  @override
  void render(Canvas canvas) {
    if (game.phase != Phase.night) {
      // 朝・昼は暗くしない(朝焼けの色だけうっすら)
      canvas.drawRect(Rect.fromLTWH(0, 0, kWorldW, kWorldH), Paint()..color = const Color(0x1EFFD9A0)..blendMode = BlendMode.plus);
      return;
    }
    final rect = Rect.fromLTWH(0, 0, kWorldW, kWorldH);
    canvas.saveLayer(rect, Paint());
    canvas.drawRect(rect, Paint()..color = const Color.fromRGBO(8, 10, 28, 0.66));
    _hole(canvas, Offset(fire.position.x, fire.position.y - 10), fire.lightRadius);
    final w = followWho();
    _hole(canvas, Offset(w.x, w.y - 10), 34);
    for (final t in game.world.children.whereType<Trap>()) {
      if (t.kind != TrapKind.spike) _hole(canvas, Offset(t.position.x, t.position.y - 8), 26);
    }
    canvas.restore();
  }

  void _hole(Canvas canvas, Offset c, double r) {
    final shader = Gradient.radial(c, r, const [Color(0xFF000000), Color(0xCC000000), Color(0x00000000)],
        const [0.0, 0.55, 1.0]);
    canvas.drawCircle(c, r, Paint()..shader = shader..blendMode = BlendMode.dstOut);
  }
}

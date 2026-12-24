// 昼に置く罠(棘・火・結界石)。夜に近づいたモンスターに効く。回数を使い切ると消える。
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flame/sprite.dart';

import 'anim_bank.dart';
import 'campaign_defs.dart';
import 'fx.dart';
import 'game.dart';
import 'sfx.dart';

class Trap extends PositionComponent {
  Trap(this.kind, this.game, {required Vector2 at, int? uses})
      : uses = uses ?? kTraps[kind]!.uses,
        super(position: at, anchor: Anchor.topLeft, size: Vector2.zero()) {
    // 棘は地面の物(人や敵が上に乗る)。立っている物は足元の y で前後を決める
    priority = kind == TrapKind.spike ? -50000 : at.y.round();
  }
  final TrapKind kind;
  final HimoriGame game;
  int uses;
  double _cool = 0, _pop = 0;
  Image? _still;
  SpriteAnimationTicker? _loop, _popTicker;
  final Paint _paint = Paint()..filterQuality = FilterQuality.none;
  final Paint _plus = Paint()
    ..filterQuality = FilterQuality.none
    ..blendMode = BlendMode.plus;

  TrapDef get def => kTraps[kind]!;

  @override
  Future<void> onLoad() async {
    switch (kind) {
      case TrapKind.spike:
        _still = await Flame.images.load('${kSpriteDir}trap_spike_idle.png');
      case TrapKind.fire:
        _still = await Flame.images.load('${kSpriteDir}trap_brazier.png');
        _loop = AnimBank.peek('flame_s', dir: kFxDir)?.animation.createTicker();
      case TrapKind.ward:
        _loop = AnimBank.peek('trap_ward_glow')?.animation.createTicker();
    }
  }

  @override
  void update(double dt) {
    _loop?.update(dt);
    if (_pop > 0) {
      _pop -= dt;
      _popTicker?.update(dt);
    }
    if (!game.playing || game.phase != Phase.night) return;
    if (_cool > 0) {
      _cool -= dt;
      return;
    }
    final near = [
      for (final m in game.monsters)
        if (m.alive && (kind != TrapKind.spike || !m.def.flying) && m.position.distanceTo(position) <= def.radius + m.bodyR * 0.5)
          m,
    ];
    if (near.isEmpty) return;
    _cool = def.every;
    uses--;
    switch (kind) {
      case TrapKind.spike:
        _popTicker = AnimBank.peek('trap_spike_pop')?.animation.clone().createTicker();
        _pop = 0.4;
        Sfx.play('mon_trap_spike', vol: 0.5);
      case TrapKind.fire:
        game.addFx(FxOnce('impact_ring', position + Vector2(0, -6), scale: def.radius * 2 / 32));
      case TrapKind.ward:
        // 遅くするのは monster 側。ここは地面の輪だけ
        game.addFx(FxOnce('magic_circle', position.clone(), scale: 0.8));
    }
    if (def.dmg > 0) {
      for (final m in near) {
        m.takeHit(def.dmg, position, magic: true);
      }
    }
    if (uses <= 0) {
      game.addFx(FxOnce('smoke_puff', position + Vector2(0, -6)));
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final s = _still;
    switch (kind) {
      case TrapKind.spike:
        final p = _popTicker;
        if (_pop > 0 && p != null) {
          p.getSprite().render(canvas, position: Vector2(-8, -12), size: Vector2(16, 16), overridePaint: _paint);
        } else if (s != null) {
          canvas.drawImage(s, const Offset(-8, -12), _paint);
        }
      case TrapKind.fire:
        if (s != null) canvas.drawImage(s, const Offset(-8, -17), _paint);
        // 炎の根元は絵の (8,6)。flame_s の根元は下から 23px 目
        _loop?.getSprite().render(canvas, position: Vector2(-12, -34), size: Vector2(24, 24), overridePaint: _plus);
      case TrapKind.ward:
        _loop?.getSprite().render(canvas, position: Vector2(-6, -17), size: Vector2(12, 20), overridePaint: _paint);
    }
  }
}

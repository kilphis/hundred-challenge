// モンスター。狙い(火か人)へ歩き、近づいたら攻撃。種類ごとの違いは defs の表と、ここの少しの分岐だけ。
import 'dart:math' as math;

import 'package:flame/components.dart';

import 'actor.dart';
import 'campaign_defs.dart';
import 'defs.dart';
import 'fx.dart';
import 'game.dart';
import 'party.dart';
import 'sfx.dart';

class Monster extends Actor {
  Monster(this.md, this.game, {required Vector2 at}) : super(md.actor, at: at);

  final MonsterDef md;
  final HimoriGame game;

  double _cool = 0.6;
  double _growl = 0;
  bool _growled = false;
  double _removeIn = 0;
  Vector2? _target;

  @override
  double get invulnSec => kMonsterInvulnSec;

  bool get isWolf => def.dirMode == DirMode.wolf5;

  // ---- 狙う先 ----
  Vector2 _pickTarget() {
    if (md.aim == Aim.human) {
      PartyMember? best;
      var bd = double.infinity;
      for (final m in game.party) {
        if (!m.alive || !m.controlled) continue; // 待機中の仲間は狙わない
        final d = m.position.distanceTo(position);
        if (d < bd) {
          bd = d;
          best = m;
        }
      }
      if (best != null) return best.position;
    }
    return game.fire.position;
  }

  // ---- 受ける ----
  /// 剣・魔法・杖の弾を受ける。`magic` なら盾を無視する。
  /// 戻り値: 防がれたら false(ダメージなし)。
  bool takeHit(int dmg, Vector2 attackerPos, {required bool magic}) {
    if (!alive) return false;
    final toAtk = (attackerPos - position)..normalize();
    final front = facing.dot(toAtk);
    if (md.shield && !magic && front > 0.3) {
      game.addFx(FxOnce('block_spark', position + Vector2(facing.x * 10, -12), above: 0));
      Sfx.play('hit_block', vol: 0.5);
      return false;
    }
    var d = dmg;
    var crit = false;
    if (md.weakBack && front < -0.3) {
      d *= 3;
      crit = true;
    }
    game.addFx(FxOnce(crit ? 'crit_star' : 'hit_spark_s', bodyPos, above: 0));
    if (crit) Sfx.play('hit_crit', vol: 0.6);
    final died = hurt(d, from: attackerPos);
    if (died) game.onMonsterDown(this);
    // のけぞり(少し押される)
    if (!died) position -= toAtk * 3;
    return true;
  }

  @override
  void onDied() => _removeIn = 1.2;

  // ---- 攻撃の当たり ----
  @override
  void onHitFrame(AState s) {
    if (s != AState.attack) return;
    Sfx.play(kAtkSfx[md.actor.id] ?? 'hit_light', vol: 0.4);
    final r = md.reach + 8;
    if (md.actor.id == 'troll') {
      game.shakeT = 0.4;
      game.addFx(FxOnce('impact_ring', position + Vector2(facing.x * 20, 0), scale: 2));
    }
    if (md.actor.id == 'spirit') {
      game.addFx(FxOnce('splash', game.fire.position + Vector2(0, -12)));
      game.addFx(FxOnce('steam_rise', game.fire.position + Vector2(0, -22)));
    }
    if (game.fire.position.distanceTo(position) <= r + 6) game.fire.hurtFire(md.attackFire);
    if (md.attackHuman > 0) {
      for (final m in game.party) {
        if (!m.alive || !m.controlled) continue; // 待機中の仲間には当たらない
        final to = m.position - position;
        if (to.length <= r && facing.dot(to.normalized()) > -0.2) m.hurt(md.attackHuman);
      }
    }
  }

  // ---- 動き ----
  @override
  void update(double dt) {
    super.update(dt);
    if (dying) {
      if (_removeIn > 0) {
        _removeIn -= dt;
        if (_removeIn <= 0) removeFromParent();
      }
      return;
    }
    if (stun > 0) return;
    _cool -= dt;
    _target = _pickTarget();
    final to = _target! - position;
    final dist = to.length;
    if (dist < 1e-3) return;
    final dir = to / dist;

    // 攻撃中: 狼は前へ跳ぶ。それ以外は止まる
    if (state == AState.attack) {
      face(dir);
      if (isWolf && frameIndex < (def.hitFrame[AState.attack] ?? 3)) position += facing * (kPounceSpeed * dt);
      return;
    }

    final fireD = game.fire.position.distanceTo(position);
    final inLight = fireD < game.fire.lightRadius;

    // 狼は光の縁で止まって唸る → そのあと忍び寄る
    if (isWolf && !_growled && fireD <= game.fire.lightRadius + kWolfEdge) {
      face(game.fire.position - position);
      if (_growl <= 0) _growl = kWolfGrowlSec;
      _growl -= dt;
      setState(AState.idle);
      if (_growl <= 0) _growled = true;
      return;
    }

    // 近づいたら攻撃
    final start = md.reach + (isWolf ? kPounceLunge : 0);
    final targetR = (_target == game.fire.position) ? 8.0 : 5.0;
    if (dist - targetR <= start && _cool <= 0) {
      _cool = isWolf ? 2.0 : (md.actor.id == 'troll' ? 4.0 : 1.4);
      face(dir);
      setState(AState.attack, force: true);
      return;
    }

    // 歩く
    var sp = def.speed;
    if (isWolf) sp = (_growled && inLight) ? def.speed : (kWolfRunSpeed[def.id] ?? 50);
    if (inLight) sp *= md.lightSlow;
    if (inLight && game.fire.scares) sp *= kScareSlow;
    if (game.traps.any((t) => t.kind == TrapKind.ward && t.position.distanceTo(position) <= t.def.radius)) sp *= kWardSlow;
    var v = dir * sp;
    if (md.zigzag > 0) {
      final perp = Vector2(-dir.y, dir.x);
      v += perp * (math.sin(clock * 5) * md.zigzag * 3);
    }
    if (dist - targetR > start * 0.6) {
      position += v * dt;
      face(v.length2 > 0 ? v : dir);
    }
    setState(isWolf && sp > def.speed + 1 ? AState.run : AState.move);
    position.x = position.x.clamp(-40, kWorldW + 40);
    position.y = position.y.clamp(-40, kWorldH + 40);
  }
}

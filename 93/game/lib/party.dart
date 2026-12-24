// パーティ(勇者・魔法使い)。操作する 1 人をキーで切り替え、もう 1 人は焚き火のそばで待つ。
import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flame/components.dart';

import 'actor.dart';
import 'defs.dart';
import 'fx.dart';
import 'game.dart';

/// キー入力を 1 つにまとめたもの(game が毎フレーム作る)。
class PlayerInput {
  Vector2 move = Vector2.zero();
  bool attack = false, cast = false, dash = false, interact = false;
  /// K を押し続けている(回転斬りの溜め)。
  bool castHeld = false;
}

enum Role { hero, mage }

/// 大技の種類。溜め(0)→ 発動(1)→ 後隙(2)の順に進む。
enum Skill { none, spin, inferno }

class PartyMember extends Actor {
  PartyMember(this.role, this.game, {required Vector2 at}) : super(role == Role.hero ? heroDef : mageDef, at: at);

  final Role role;
  final HimoriGame game;
  bool controlled = false;
  Magic magic = kDefaultMagic;

  double _dashT = 0, _dashCd = 0, _magicCd = 0, _healT = 0;
  Vector2 _dashDir = Vector2(1, 0);
  /// 待つ場所(焚き火からの差)。
  Vector2 restSpot = Vector2(0, 22);

  // ---- 大技(回転斬り・灼熱) ----
  Skill skill = Skill.none;
  /// 0 溜め / 1 発動(回転中) / 2 後隙。
  int skillPhase = 0;
  double skillT = 0;
  /// 灼熱の爆心。溜めを始めた瞬間の前方で決まる(撃つまで動かない)。
  Vector2 skillAt = Vector2.zero();
  double _spinA0 = 0;
  bool _cued = false;

  bool get skilling => skill != Skill.none;
  double get skillCdLeft => _magicCd;
  double get skillRadius => skill == Skill.spin ? kSpinRadius : kInfernoRadius;
  /// 溜めの進み 0〜1(地面の輪の描画に使う)。
  double get windFrac => skillPhase == 0 ? 1 - skillT / _windTotal : 1;
  double get _windTotal => skill == Skill.spin ? kSpinWind : kInfernoWind;

  void startSkill(Skill s) {
    skill = s;
    skillPhase = 0;
    _cued = false;
    skillT = _windTotal;
    _magicCd = s == Skill.spin ? kSpinCd : kInfernoCd;
    glowColor = const Color(0xFFFF9A3C);
    if (s == Skill.inferno) {
      skillAt = position + facing * kInfernoReach;
      skillAt.x = skillAt.x.clamp(8, kWorldW - 8);
      skillAt.y = skillAt.y.clamp(game.stage.walkTop, kWorldH - 4);
    } else {
      skillAt = position;
      _spinA0 = math.atan2(facing.y, facing.x);
    }
    setState(AState.idle);
    game.onSkillStart(this);
  }

  void cancelSkill() {
    skill = Skill.none;
    glow = 0;
  }

  void _tickSkill(double dt, PlayerInput inp) {
    skillT -= dt;
    if (stun <= 0) setState(AState.idle);
    switch (skillPhase) {
      case 0:
        // 溜め: 体が脈打って染まる。回転斬りは長押し(溜め切ったら離すと発動、早く離すと中止)
        final hold = skill == Skill.spin;
        if (hold && skillT < 0) skillT = 0;
        glow = windFrac * (0.55 + 0.45 * math.sin(clock * 28).abs());
        if (hold && skillT > 0 && !inp.castHeld) {
          cancelSkill();
          _magicCd = 0; // 溜め切る前に離したなら、無かったことにする
          return;
        }
        if (hold && skillT <= 0 && !_cued) {
          _cued = true;
          game.addFx(FxOnce('glint', bodyPos + Vector2(0, -8)));
        }
        if (skillT <= 0 && (!hold || !inp.castHeld)) {
          if (skill == Skill.spin) {
            skillPhase = 1;
            skillT = kSpinAct;
            game.spinSlash(this);
          } else {
            skillPhase = 2;
            skillT = kInfernoRecover;
            game.infernoBlast(this);
          }
          glow = 0;
        }
      case 1:
        // 回転: 2 周する(前・横・後ろの絵が順に出て回って見える)
        final a = _spinA0 + (1 - skillT / kSpinAct) * math.pi * 4;
        face(Vector2(math.cos(a), math.sin(a)));
        if (skillT <= 0) {
          skillPhase = 2;
          skillT = kSpinRecover;
        }
      case _:
        // 後隙: ふらつく(青白く、だんだん戻る)
        glowColor = const Color(0xFF9FB4FF);
        final total = skill == Skill.spin ? kSpinRecover : kInfernoRecover;
        glow = (skillT / total).clamp(0, 1) * 0.5;
        if (skillT <= 0) cancelSkill();
    }
  }

  String get name => role == Role.hero ? '勇者' : '魔法使い';

  /// レベルで伸びた最大 HP を反映する(足りない分は少し回復)。
  void applyLevel(int level) {
    final nm = (def.hp * levelScale(level)).round();
    if (nm > maxHp && alive) hp = math.min(nm, hp + (nm - maxHp));
    maxHp = nm;
  }

  int get damage => math.max(1, (def.atk * levelScale(game.level)).round());

  // ---- 入力 → 動き ----
  void drive(PlayerInput inp, double dt) {
    if (!alive || dying) return;
    if (_dashCd > 0) _dashCd -= dt;
    if (_magicCd > 0) _magicCd -= dt;
    if (skilling) {
      _tickSkill(dt, inp);
      return;
    }
    final busy = state == AState.attack || state == AState.cast;
    if (stun > 0) return;

    if (inp.dash && role == Role.hero && _dashCd <= 0 && inp.move.length2 > 0) {
      _dashT = kHeroDashSec;
      _dashCd = 0.7;
      _dashDir = inp.move.normalized();
    }
    if (_dashT > 0) {
      _dashT -= dt;
      face(_dashDir);
      _step(_dashDir * (kHeroDashSpeed * dt));
      setState(AState.move);
      return;
    }
    if (!busy) {
      if (inp.attack) {
        setState(AState.attack, force: true);
        return;
      }
      if (inp.cast && _magicCd <= 0) {
        if (role == Role.hero) {
          startSkill(Skill.spin);
          return;
        }
        if (magic == Magic.inferno) {
          startSkill(Skill.inferno);
          return;
        }
        _magicCd = kMagicCooldown;
        setState(AState.cast, force: true);
        return;
      }
    }
    if (busy) return;
    if (inp.move.length2 > 0) {
      final d = inp.move.normalized();
      face(d);
      _step(d * (def.speed * dt));
      setState(AState.move);
    } else {
      setState(AState.idle);
    }
  }

  /// 待っているとき: 焚き火のそばへ歩いて、体力が少しずつ戻る。
  void wait(double dt) {
    if (!alive || dying) return;
    final spot = game.fire.position + restSpot;
    final to = spot - position;
    if (to.length > 2) {
      face(to);
      _step(to.normalized() * (def.speed * 0.8 * dt));
      if (stun <= 0) setState(AState.move);
    } else if (stun <= 0 && state != AState.attack) {
      face(game.fire.position - position);
      setState(AState.idle);
    }
    _healT += dt;
    if (_healT >= 5 && hp < maxHp) {
      _healT = 0;
      hp += 1;
    }
  }

  void _step(Vector2 d) {
    position += d;
    position.x = position.x.clamp(8, kWorldW - 8);
    position.y = position.y.clamp(game.stage.walkTop, kWorldH - 4);
    position.setFrom(game.pushOut(position, 5));
    // 焚き火には入らない
    final off = position - game.fire.position;
    const r = 12.0;
    if (off.length < r) position = game.fire.position + (off.length < 1e-3 ? Vector2(0, r) : off.normalized() * r);
  }

  // ---- 当たりが出る瞬間 ----
  @override
  void onHitFrame(AState s) {
    if (s == AState.attack) {
      role == Role.hero ? game.swordSwing(this) : game.staffBolt(this);
    } else if (s == AState.cast) {
      game.castMagic(this);
    }
  }

  @override
  bool hurt(int dmg, {Vector2? from}) {
    if (!controlled) return false; // 待っている仲間は攻撃を受けない
    final before = hp;
    final died = super.hurt(dmg, from: from);
    if (skilling && (died || (hp < before && skillPhase == 0))) {
      // 溜めの最中に殴られたら技は潰れる(クールダウンは戻らない)
      cancelSkill();
      game.onSkillBroken(this);
    }
    if (died) game.onMemberDown(this);
    return died;
  }
}

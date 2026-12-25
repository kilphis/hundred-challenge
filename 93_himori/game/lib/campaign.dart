// 5 晩の通し: 夜 → 朝(結果)→ 昼(薪集め・罠)→ 次の夜。5 晩目の朝で勝ち。
import 'dart:math' as math;

import 'package:flame/components.dart';

import 'campaign_defs.dart';
import 'defs.dart';
import 'fx.dart';
import 'game.dart';
import 'monster.dart';
import 'night.dart';
import 'rain.dart';
import 'sfx.dart';
import 'traps.dart';

/// ある晩の始まりの持ち物。負けたときはここからやり直す。
class Save {
  const Save({this.night = 1, this.level = 1, this.exp = 0, this.wood = 0, this.kills = 0, this.minFire = kFireMax, this.traps = const []});
  final int night, level, exp, wood, kills;
  final double minFire;
  final List<(TrapKind, double, double, int)> traps;
}

extension Campaign on HimoriGame {
  NightSpec get spec => kNights[nightNo - 1];
  Iterable<Trap> get traps => world.children.whereType<Trap>();

  Save snapshot() => Save(
        night: nightNo,
        level: level,
        exp: exp,
        wood: wood,
        kills: kills,
        minFire: minFire,
        traps: [for (final t in traps) (t.kind, t.position.x, t.position.y, t.uses)],
      );

  /// 持ち物を戻す(ゲームを作り直した直後)。
  void restore(Save s) {
    nightNo = s.night;
    level = s.level;
    exp = s.exp;
    wood = s.wood;
    kills = s.kills;
    minFire = s.minFire;
    for (final p in party) {
      p.applyLevel(level);
      p.hp = p.maxHp;
    }
    for (final (k, x, y, u) in s.traps) {
      world.add(Trap(k, this, at: Vector2(x, y), uses: u));
    }
    nightStart = s;
  }

  /// 夜を始める(時計・火・雨)。
  void beginNight() {
    phase = Phase.night;
    nightKills = 0;
    nightMinFire = kFireMax;
    fire.power = math.max(fire.power, kFireStart);
    fire.decayMul = spec.rain ? kRainDecayMul : 1;
    _clearGround();
    night.removeFromParent();
    night = NightDirector(this);
    world.add(night);
    if (spec.rain) world.add(Rain(this));
    Sfx.stopLoops().then((_) => Sfx.startLoops(rain: spec.rain));
    say('第$nightNo夜 — ${spec.title}', sec: 4);
  }

  void _clearGround() {
    for (final c in [...world.children.whereType<WoodItem>(), ...world.children.whereType<Rain>()]) {
      c.removeFromParent();
    }
  }

  /// 夜明け。残った敵は朝日で消え、倒れた仲間は起きる。最後の晩なら勝ち。
  void dawn() {
    if (won || lost || phase != Phase.night) return;
    endSec = 0;
    for (final m in world.children.whereType<Monster>().toList()) {
      addFx(FxOnce('poof', m.bodyPos));
      m.removeFromParent();
    }
    _clearGround();
    for (final p in party) {
      p.cancelSkill();
      p.hp = p.maxHp;
      p.stun = 0;
      p.invuln = 0;
      p.setState(AState.idle, force: true);
    }
    fire.barrier = 0;
    fire.decayMul = 1;
    Sfx.stopLoops();
    addFx(FxOnce('star_burst', fire.position + Vector2(0, -20), scale: 2));
    if (nightNo >= kNights.length) {
      won = true;
      addFx(FxOnce('shine_ring', fire.position + Vector2(0, -20), scale: 3));
      Sfx.play('game_win', vol: 0.8);
    } else {
      phase = Phase.morning;
      Sfx.play('chip_stageclear', vol: 0.7);
    }
  }

  void beginDay() {
    if (phase != Phase.morning) return;
    phase = Phase.day;
    dayLeft = kDaySec;
    dayWoodNext = 0;
    say('昼: 薪を集めて 罠を置こう', sec: 3);
    Sfx.startLoops();
  }

  void endDay() {
    if (phase != Phase.day) return;
    nightNo++;
    beginNight();
    nightStart = snapshot();
  }

  void tickDay(double dt) {
    dayLeft -= dt;
    dayWoodNext -= dt;
    if (dayWoodNext <= 0 && woodsOnGround < kDayWoodMax) {
      dayWoodNext = kDayWoodEvery;
      final s = stage.woodSpots[rng.nextInt(stage.woodSpots.length)];
      final at = s + Vector2(rng.nextDouble() * 16 - 8, rng.nextDouble() * 8);
      world.add(WoodItem(at));
      addFx(FxOnce('glint', at + Vector2(0, -6)));
    }
    if (dayLeft <= 0) endDay();
  }

  void cycleTrap() {
    trapKind = TrapKind.values[(trapKind.index + 1) % TrapKind.values.length];
    Sfx.play('ui_click');
  }

  /// 操作中の人の足元に罠を置く(昼だけ)。置けたら true。
  bool placeTrap() {
    if (phase != Phase.day || !playing) return false;
    final d = kTraps[trapKind]!;
    final at = current.position.clone();
    String? no;
    if (wood < d.cost) {
      no = '薪が 足りない(${d.cost} 本)';
    } else if (traps.length >= kMaxTraps) {
      no = '罠は $kMaxTraps 個まで';
    } else if (at.distanceTo(fire.position) < kTrapMinFromFire) {
      no = '焚き火に 近すぎる';
    } else if (traps.any((t) => t.position.distanceTo(at) < kTrapMinGap)) {
      no = '罠が 近すぎる';
    }
    if (no != null) {
      say(no, sec: 1.5);
      return false;
    }
    wood -= d.cost;
    world.add(Trap(trapKind, this, at: at));
    addFx(FxOnce('dust_puff', at));
    Sfx.play('mon_trap_ward', vol: 0.5);
    return true;
  }
}

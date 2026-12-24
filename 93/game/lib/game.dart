// 火守(ひもり)— 焚き火を夜明けまで守る。勇者・魔法使い(Q で切替)。流れ: タイトル → 夜 → 夜明け(勝ち)/ 全滅・火が消える(負け)。
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame/experimental.dart' show Rectangle;
import 'package:flame/flame.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

import 'anim_bank.dart';
import 'campaign.dart';
import 'campaign_defs.dart';
import 'defs.dart';
import 'fire.dart';
import 'fx.dart';
import 'hud.dart';
import 'monster.dart';
import 'night.dart';
import 'night_defs.dart';
import 'party.dart';
import 'scenery.dart';
import 'sfx.dart';

export 'campaign.dart';

/// 夜(戦う)・朝(結果の画面)・昼(薪集めと罠)。
enum Phase { night, morning, day }

class HimoriGame extends FlameGame with KeyboardEvents {
  /// [autostart] false = タイトルから(アプリ)。true = すぐ夜が始まる(テスト・やり直し)。
  HimoriGame({int seed = 7, bool autostart = true, this.onRestart, this.save})
      : rng = math.Random(seed),
        started = autostart,
        super(camera: CameraComponent.withFixedResolution(width: kViewW, height: kViewH));

  final math.Random rng;
  late final Campfire fire;
  late final PartyMember hero, mage;
  late final List<PartyMember> party;
  int active = 0;

  int level = 1, exp = 0, wood = 0, kills = 0;
  double levelUpT = 0, hitStop = 0;
  bool lost = false, won = false, started;
  bool halted = false;
  /// やり直し(アプリが新しいゲームを作る)。null = 最初の晩から。
  final void Function(Save? save)? onRestart;
  /// この持ち物・この晩から始める。
  final Save? save;

  // ---- 通し(campaign.dart) ----
  Phase phase = Phase.night;
  int nightNo = 1, nightKills = 0;
  double nightMinFire = kFireMax, dayLeft = 0, dayWoodNext = 0, shakeT = 0;
  TrapKind trapKind = TrapKind.spike;
  Save nightStart = const Save();
  /// テスト・調整用: 始める晩。`--dart-define=START_NIGHT=4`
  static const int startNight = int.fromEnvironment('START_NIGHT', defaultValue: 1);
  late NightDirector night;
  late StageData stage;
  double minFire = kFireMax;
  String banner = '';
  double bannerT = 0, _endT = 0, _autoFeedT = 0;
  /// デバッグ: 1〜6 で敵を出す・H で群れ。`./run.sh --dart-define=DEBUG_KEYS=true`
  static const bool debugKeys = bool.fromEnvironment('DEBUG_KEYS');

  bool get playing => started && !won && !lost && !halted && phase != Phase.morning;
  /// 結果の画面が出てからの秒(すぐ R で飛ばさないため)。
  // ignore: unnecessary_getters_setters
  double get endSec => _endT;
  set endSec(double v) => _endT = v;
  int get woodsOnGround => world.children.whereType<WoodItem>().length;
  /// 毎フレーム作る入力(操作中の 1 人に渡す)。
  final PlayerInput input = PlayerInput();
  final Set<LogicalKeyboardKey> _keys = {};
  bool _atk = false, _cast = false, _dash = false, _act = false;
  /// テスト用: K を押し続けている扱いにする。
  bool holdCast = false;

  PartyMember get current => party[active];
  Iterable<Monster> get monsters => world.children.whereType<Monster>();

  @override
  Future<void> onLoad() async {
    Flame.images.prefix = '';
    for (final n in kFxNames) {
      await AnimBank.load(n, dir: kFxDir);
    }
    for (final n in ['item_wood_glow', 'trap_spike_pop', 'trap_ward_glow']) {
      await AnimBank.load(n);
    }
    for (final d in [heroDef, mageDef, ...kMonsters.values.map((m) => m.actor)]) {
      await AnimBank.preload(d);
    }
    await Sfx.init();
    final c = Vector2(kWorldW / 2, kWorldH / 2 + 10);
    stage = await StageData.load(kStageDefault);
    world.add(Ground(stage));
    world.addAll(stage.props.map(Prop.new));
    fire = Campfire(c.clone());
    world.add(fire);
    hero = PartyMember(Role.hero, this, at: c + Vector2(-24, 24))..restSpot = Vector2(-26, 20);
    mage = PartyMember(Role.mage, this, at: c + Vector2(24, 24))..restSpot = Vector2(26, 20);
    party = [hero, mage];
    world.addAll(party);
    world.add(LightLayer(fire, () => current.position, this));
    night = NightDirector(this);
    world.add(night);
    camera.viewport.add(Hud(this));
    _switchTo(0);
    camera.setBounds(Rectangle.fromLTWH(kViewW / 2, kViewH / 2, kWorldW - kViewW, kWorldH - kViewH));
    camera.follow(current, snap: true);
    restore(save ?? Save(night: startNight.clamp(1, kNights.length)));
    if (started) _begin();
  }

  // ---- 流れ ----
  void _begin() {
    Sfx.play('game_start');
    beginNight();
  }

  void start() {
    if (started) return;
    started = true;
    _begin();
  }

  void lose() {
    if (won || lost) return;
    lost = true;
    _endT = 0;
    Sfx.stopLoops();
    Sfx.play('game_lose', vol: 0.8);
  }

  void say(String text, {double sec = 3}) {
    banner = text;
    bannerT = sec;
  }

  /// 通れない所(茂み)に入らないよう、人の位置を押し出す。r = 人の足元の半径。
  Vector2 pushOut(Vector2 p, double r) {
    final out = p.clone();
    for (final d in stage.props) {
      for (final (c, cr) in d.solid) {
        final off = out - c;
        final min = cr + r;
        if (off.length2 < min * min) {
          out.setFrom(c + (off.length < 1e-3 ? Vector2(0, 1) : off.normalized()) * min);
        }
      }
    }
    return out;
  }

  // ---- 切り替え ----
  void _switchTo(int i) {
    active = i;
    for (var k = 0; k < party.length; k++) {
      party[k].controlled = k == i;
    }
    if (isLoaded) camera.follow(current);
  }

  static const _magicName = {Magic.barrier: '結界', Magic.beam: '光線', Magic.heal: '回復', Magic.inferno: '灼熱'};

  /// 魔法使いの魔法を 結界 → 光線 → 回復 → 灼熱 の順に切り替える(E)。
  void cycleMagic() {
    mage.magic = Magic.values[(mage.magic.index + 1) % Magic.values.length];
    say('魔法: ${_magicName[mage.magic]}', sec: 1.5);
    Sfx.play('ui_click');
  }

  void swap() {
    final other = 1 - active;
    if (party[other].alive && playing && !current.skilling) {
      _switchTo(other);
      Sfx.play('mon_party_swap');
    }
  }

  void onMemberDown(PartyMember m) {
    final other = party.firstWhere((p) => p != m, orElse: () => m);
    Sfx.play('mon_party_down');
    if (other.alive) {
      _switchTo(party.indexOf(other));
      say('${m.role == Role.hero ? '勇者' : '魔法使い'}が倒れた! 交代');
    } else {
      lose();
    }
  }

  // ---- 出現 ----
  Monster spawn(String id, {Vector2? at}) {
    final md = kMonsters[id]!;
    final p = at ?? _edgePoint();
    final m = Monster(md, this, at: p);
    world.add(m);
    return m;
  }

  Vector2 _edgePoint() {
    final side = rng.nextInt(4);
    final t = rng.nextDouble();
    return switch (side) {
      0 => Vector2(t * kWorldW, -10),
      1 => Vector2(t * kWorldW, kWorldH + 10),
      2 => Vector2(-10, t * kWorldH),
      _ => Vector2(kWorldW + 10, t * kWorldH),
    };
  }

  /// 遠吠えのあと群れが来る: 同じ側から数頭(長がいれば先頭)。
  void spawnPack({int n = 3, bool alpha = false}) {
    final base = _edgePoint();
    if (alpha) spawn('wolf_alpha', at: base.clone());
    for (var i = 0; i < n; i++) {
      spawn(i == n - 1 && n > 2 ? 'wolf_black' : 'wolf', at: base + Vector2(rng.nextDouble() * 24 - 12, rng.nextDouble() * 24 - 12));
    }
  }

  void addFx(Component c) => world.add(c);

  // ---- 攻撃 ----
  void swordSwing(PartyMember m) {
    final f = m.facing;
    final name = f.y.abs() > f.x.abs() * 1.5 ? 'slash_v' : (f.y.abs() > f.x.abs() * 0.5 ? 'slash_d' : 'slash_h');
    addFx(FxOnce(name, m.bodyPos + f * 14, flipX: f.x < 0));
    Sfx.play('atk_slash', vol: 0.45);
    var hit = false;
    for (final mon in monsters.toList()) {
      if (!mon.alive) continue;
      final to = mon.position - m.position;
      if (to.length <= kSwordLen + mon.bodyR && f.dot(to.normalized()) > kSwordArcCos) {
        hit |= mon.takeHit(m.damage, m.position, magic: false);
      }
    }
    if (hit) {
      hitStop = kHitStopSec;
      Sfx.play('hit_light', vol: 0.5);
    }
  }

  /// 魔法使いの通常攻撃(杖の光の弾。近くの正面)。
  void staffBolt(PartyMember m) {
    final f = m.facing;
    addFx(BeamFx(m.bodyPos, f.clone(), 44, life: 0.12));
    for (final mon in monsters.toList()) {
      if (_inBeam(m.bodyPos, f, 44, 5, mon)) mon.takeHit(m.damage, m.position, magic: true);
    }
  }

  void castMagic(PartyMember m) {
    switch (m.magic) {
      case Magic.beam:
        final f = m.facing;
        Sfx.play('magic_thunder', vol: 0.55);
        addFx(BeamFx(m.bodyPos, f.clone(), kBeamLen));
        for (final mon in monsters.toList()) {
          if (_inBeam(m.bodyPos, f, kBeamLen, kBeamHalfW, mon)) {
            mon.takeHit(math.max(1, (levelScale(level) * 1.0).round()), m.position, magic: true);
          }
        }
      case Magic.heal:
        Sfx.play('get_heal');
        addFx(FxOnce('heal', m.bodyPos + Vector2(0, -6)));
        for (final p in party) {
          if (p.alive) p.hp = math.min(p.maxHp, p.hp + (kHealAmount * levelScale(level)).round());
        }
        fire.feed(5);
      case Magic.inferno:
        break; // 灼熱は溜めのある大技。PartyMember.startSkill が受け持つ
      case Magic.barrier:
        Sfx.play('atk_charge');
        addFx(FxOnce('shield_bubble', fire.position + Vector2(0, -12), scale: 1.5));
        fire.barrier = 4;
    }
  }

  // ---- 大技 ----
  /// 溜めの始まり: 地面に範囲の輪を出す。
  void onSkillStart(PartyMember m) {
    Sfx.play('atk_charge', vol: 0.7);
    world.add(SkillTelegraph(m));
  }

  void onSkillBroken(PartyMember m) {
    addFx(FxOnce('smoke_puff', m.bodyPos, scale: 0.8));
    say('技が潰れた!', sec: 1.2);
  }

  /// 敵を爆心から外へ押す。
  void _knock(Monster mon, Vector2 from) {
    if (!mon.alive) return;
    final d = mon.position - from;
    if (d.length2 < 1e-4) return;
    mon.position += d.normalized() * kSkillKnock;
  }

  /// 勇者の回転斬り: まわり全部を斬る(溜めの終わりに 1 回)。
  void spinSlash(PartyMember m) {
    Sfx.play('atk_slash_big', vol: 0.7);
    final c = m.bodyPos;
    addFx(FxOnce('impact_ring', c, scale: kSpinRadius * 2 / 32));
    for (final (dx, dy, n, flip) in const [
      (1.0, 0.0, 'slash_h', false), (-1.0, 0.0, 'slash_h', true), (0.0, 1.0, 'slash_v', false), (0.0, -1.0, 'slash_v', true),
    ]) {
      addFx(FxOnce(n, c + Vector2(dx, dy) * (kSpinRadius * 0.6), flipX: flip, scale: 1.6));
    }
    var hits = 0;
    for (final mon in monsters.toList()) {
      if (!mon.alive) continue;
      if (mon.position.distanceTo(m.position) <= kSpinRadius + mon.bodyR) {
        if (mon.takeHit(m.damage * kSpinDmgMul, m.position, magic: kSpinBreaksShield)) {
          hits++;
          _knock(mon, m.position);
        }
      }
    }
    if (hits > 0) hitStop = kHitStopSec * (1 + math.min(hits, 4));
  }

  /// 魔法使いの灼熱: 前方の一点に爆炎。
  void infernoBlast(PartyMember m) {
    Sfx.play('magic_fire', vol: 0.7);
    Sfx.play('boom_small', vol: 0.6);
    final c = m.skillAt;
    addFx(FxOnce('impact_ring', c + Vector2(0, -6), scale: kInfernoRadius * 2 / 32));
    addFx(FxOnce('star_burst', c + Vector2(0, -10), scale: 2));
    for (var i = 0; i < 7; i++) {
      final a = rng.nextDouble() * math.pi * 2, r = rng.nextDouble() * kInfernoRadius * 0.85;
      addFx(FxOnce('flame_l', c + Vector2(math.cos(a), math.sin(a) * 0.7) * r, scale: 1.2, above: 12));
    }
    var hits = 0;
    for (final mon in monsters.toList()) {
      if (!mon.alive) continue;
      if (mon.position.distanceTo(c) <= kInfernoRadius + mon.bodyR) {
        if (mon.takeHit(m.damage * kInfernoDmgMul, m.position, magic: true)) {
          hits++;
          _knock(mon, c);
        }
      }
    }
    if (hits > 0) hitStop = kHitStopSec * (1 + math.min(hits, 4));
  }

  bool _inBeam(Vector2 from, Vector2 dir, double len, double halfW, Monster mon) {
    if (!mon.alive) return false;
    final to = mon.bodyPos - from;
    final along = to.dot(dir);
    if (along < 0 || along > len + mon.bodyR) return false;
    final side = (to - dir * along).length;
    return side <= halfW + mon.bodyR;
  }

  // ---- 倒した ----
  void onMonsterDown(Monster m) {
    kills++;
    nightKills++;
    exp += m.md.exp;
    addFx(FxOnce('poof', m.bodyPos, scale: 0.7));
    Sfx.play(kDieSfx[m.md.actor.id] ?? 'dead_enemy', vol: 0.5);
    while (exp >= expToNext(level)) {
      exp -= expToNext(level);
      level++;
      levelUpT = 1.5;
      for (final p in party) {
        p.applyLevel(level);
      }
      addFx(FxOnce('star_burst', current.bodyPos + Vector2(0, -8)));
      Sfx.play('get_levelup', vol: 0.7);
    }
    if (rng.nextDouble() < m.md.dropWood) world.add(WoodItem(m.position.clone()));
  }

  // ---- 毎フレーム ----
  @override
  void update(double dt) {
    if (isLoaded) {
      if (halted) return;
      if (hitStop > 0) {
        hitStop -= dt;
        return;
      }
      if (levelUpT > 0) levelUpT -= dt;
      if (bannerT > 0) bannerT -= dt;
      if (won || lost || phase == Phase.morning) _endT += dt;
      if (shakeT > 0) shakeT -= dt;
      camera.viewfinder.anchor = shakeT > 0 ? Anchor(0.5 + math.sin(shakeT * 90) * shakeT * 0.03, 0.5) : Anchor.center;
      fire.frozen = !playing || phase == Phase.day;
      input
        ..move = _moveVec()
        ..attack = _atk
        ..cast = _cast
        ..castHeld = holdCast || _keys.contains(LogicalKeyboardKey.keyK)
        ..dash = _dash
        ..interact = _act;
      for (final p in party) {
        p.controlled && playing ? p.drive(input, dt) : p.wait(dt);
      }
      if (playing) {
        _pickupAndFeed();
        _autoFeed(dt);
        if (phase == Phase.day) tickDay(dt);
        if (phase == Phase.night) {
          minFire = math.min(minFire, fire.power);
          nightMinFire = math.min(nightMinFire, fire.power);
        }
        Sfx.fireVolume(fire.power);
        if (fire.out) {
          say('火が消えた…');
          lose();
        }
      }
      _atk = _cast = _dash = _act = false;
    }
    super.update(dt);
  }

  void _pickupAndFeed() {
    for (final w in world.children.whereType<WoodItem>().toList()) {
      if (w.position.distanceTo(current.position) < 12 && current.alive) {
        wood++;
        w.removeFromParent();
        Sfx.play('mon_wood_pick');
      }
    }
    if (input.interact && wood > 0 && current.position.distanceTo(fire.position) < 34) {
      wood--;
      _feedFire();
    }
  }

  void _feedFire() {
    fire.feed(kWoodFeed);
    Sfx.play('mon_wood_throw');
    Sfx.play('obj_wood', vol: 0.4);
    addFx(FxOnce('smoke_puff', fire.position + Vector2(0, -18), scale: 0.8));
  }

  /// 待っている仲間は、火が弱ってきたら薪をくべてくれる。
  void _autoFeed(double dt) {
    _autoFeedT -= dt;
    if (_autoFeedT > 0 || wood <= 0 || fire.power >= kAutoFeedBelow) return;
    final helper = party.where((p) => !p.controlled && p.alive && p.position.distanceTo(fire.position) < 40);
    if (helper.isEmpty) return;
    _autoFeedT = 2;
    wood--;
    _feedFire();
  }

  Vector2 _moveVec() {
    final k = _keys;
    final x = (k.contains(LogicalKeyboardKey.keyD) || k.contains(LogicalKeyboardKey.arrowRight) ? 1 : 0) -
        (k.contains(LogicalKeyboardKey.keyA) || k.contains(LogicalKeyboardKey.arrowLeft) ? 1 : 0);
    final y = (k.contains(LogicalKeyboardKey.keyS) || k.contains(LogicalKeyboardKey.arrowDown) ? 1 : 0) -
        (k.contains(LogicalKeyboardKey.keyW) || k.contains(LogicalKeyboardKey.arrowUp) ? 1 : 0);
    return Vector2(x.toDouble(), y.toDouble());
  }

  /// テスト・撮影用: 1 回分の入力を直接入れる。
  void press({bool attack = false, bool cast = false, bool dash = false, bool act = false}) {
    _atk |= attack;
    _cast |= cast;
    _dash |= dash;
    _act |= act;
  }

  static final _spawnKeys = {
    LogicalKeyboardKey.digit1: 'slime',
    LogicalKeyboardKey.digit2: 'bat',
    LogicalKeyboardKey.digit3: 'goblin',
    LogicalKeyboardKey.digit4: 'spirit',
    LogicalKeyboardKey.digit5: 'troll',
    LogicalKeyboardKey.digit6: 'wolf',
  };

  @override
  KeyEventResult onKeyEvent(KeyEvent event, Set<LogicalKeyboardKey> keysPressed) {
    _keys
      ..clear()
      ..addAll(keysPressed);
    if (event is KeyDownEvent) {
      final k = event.logicalKey;
      final go = k == LogicalKeyboardKey.space || k == LogicalKeyboardKey.enter || k == LogicalKeyboardKey.keyJ;
      if (!started) {
        if (go) start();
        return KeyEventResult.handled;
      }
      if (won || lost) {
        // R = この晩をもう一度 / T = 最初の晩から(勝ったあとはどれも最初から)
        if (_endT > 1) {
          if (won && (go || k == LogicalKeyboardKey.keyR || k == LogicalKeyboardKey.keyT)) onRestart?.call(null);
          if (lost && (go || k == LogicalKeyboardKey.keyR)) onRestart?.call(nightStart);
          if (lost && k == LogicalKeyboardKey.keyT) onRestart?.call(null);
        }
        return KeyEventResult.handled;
      }
      if (phase == Phase.morning) {
        if (_endT > 1 && go) beginDay();
        return KeyEventResult.handled;
      }
      if (k == LogicalKeyboardKey.escape || k == LogicalKeyboardKey.keyP) {
        halted = !halted;
        halted ? Sfx.stopLoops() : Sfx.startLoops(rain: phase == Phase.night && spec.rain);
        return KeyEventResult.handled;
      }
      if (halted) return KeyEventResult.handled;
      if (phase == Phase.day) {
        if (k == LogicalKeyboardKey.keyF) placeTrap();
        if (k == LogicalKeyboardKey.keyG) cycleTrap();
        if (k == LogicalKeyboardKey.enter) endDay();
      }
      if (k == LogicalKeyboardKey.keyE) cycleMagic();
      if (k == LogicalKeyboardKey.keyJ) _atk = true;
      if (k == LogicalKeyboardKey.keyK) _cast = true;
      if (k == LogicalKeyboardKey.space) _act = true;
      if (k == LogicalKeyboardKey.shiftLeft || k == LogicalKeyboardKey.shiftRight) _dash = true;
      if (k == LogicalKeyboardKey.keyQ) swap();
      if (debugKeys) {
        // N = 夜を明けさせる / 昼を終える
        if (k == LogicalKeyboardKey.keyN) phase == Phase.day ? endDay() : dawn();
        if (k == LogicalKeyboardKey.keyH) spawnPack(n: 3, alpha: rng.nextBool());
        final id = _spawnKeys[k];
        if (id != null) spawn(id);
      }
    }
    return KeyEventResult.handled;
  }
}

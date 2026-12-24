// 1 晩の進行役。時間を数え、台本(campaign_defs.dart)どおりに敵・遠吠え・光る薪を出し、夜明けで勝ちにする。
import 'package:flame/components.dart';

import 'campaign_defs.dart';
import 'fx.dart';
import 'game.dart';
import 'night_defs.dart';
import 'sfx.dart';

class NightDirector extends Component {
  NightDirector(this.game)
      : spec = game.spec,
        _next = [for (final b in game.spec.bands) b.from];
  final HimoriGame game;
  final NightSpec spec;
  final List<double> _next;
  bool _bossOut = false;
  final List<double> _packAt = [];
  final List<bool> _packAlpha = [];
  int _howls = 0;
  double _woodNext = kWoodFirst;

  /// 夜が始まってからの秒。
  double t = 0;
  double get left => (kNightSec - t).clamp(0, kNightSec).toDouble();
  double get progress => (t / kNightSec).clamp(0, 1).toDouble();

  @override
  void update(double dt) {
    if (!game.playing || game.phase != Phase.night) return;
    t += dt;
    _boss();
    _bands();
    _howl();
    _wood();
    if (t >= kNightSec) game.dawn();
  }

  void _boss() {
    final at = spec.bossAt;
    if (_bossOut || at == null || t < at) return;
    _bossOut = true;
    game.spawn('troll');
    game.shakeT = 0.8;
    Sfx.play('mon_troll_roar', vol: 0.9);
    game.say('地面が揺れる… 大きいのが来る', sec: 3.5);
  }

  void _bands() {
    for (var i = 0; i < spec.bands.length; i++) {
      final b = spec.bands[i];
      if (t < b.from || t > b.to || t < _next[i]) continue;
      _next[i] = t + b.every;
      for (var k = 0; k < b.n; k++) {
        if (game.monsters.where((m) => m.alive).length >= kMaxMonsters) break;
        game.spawn(_pick(b.mix));
      }
    }
  }

  String _pick(Map<String, int> mix) {
    var r = game.rng.nextInt(mix.values.fold(0, (a, b) => a + b));
    for (final e in mix.entries) {
      r -= e.value;
      if (r < 0) return e.key;
    }
    return mix.keys.first;
  }

  /// 遠吠えが聞こえて、少しあとに群れが走ってくる。
  void _howl() {
    final howlAt = spec.howlAt;
    if (_howls < howlAt.length && t >= howlAt[_howls]) {
      _packAt.add(t + kHowlDelay);
      _packAlpha.add(spec.alphaLast && _howls == howlAt.length - 1);
      _howls++;
      Sfx.play(_howls == 1 ? 'nat_wolf_howl_night' : 'wolf_howl_pack', vol: 0.9);
      game.say('遠くで 遠吠えが…', sec: 3.5);
    }
    for (var i = _packAt.length - 1; i >= 0; i--) {
      if (t >= _packAt[i]) {
        game.spawnPack(n: spec.packSize, alpha: _packAlpha[i]);
        _packAt.removeAt(i);
        _packAlpha.removeAt(i);
      }
    }
  }

  /// 暗がりの木のそばで薪が光る。
  void _wood() {
    if (t < _woodNext) return;
    _woodNext = t + kWoodEvery;
    if (game.woodsOnGround >= kWoodMaxOnGround) return;
    final spots = game.stage.woodSpots.where((s) => s.distanceTo(game.fire.position) >= kWoodMinFromFire).toList();
    if (spots.isEmpty) return;
    final s = spots[game.rng.nextInt(spots.length)];
    final at = s + Vector2(game.rng.nextDouble() * 10 - 5, game.rng.nextDouble() * 4);
    game.world.add(WoodItem(at));
    game.addFx(FxOnce('glint', at + Vector2(0, -6)));
  }
}

// 効果音とずっと鳴る音。窓なしのテストでは鳴らさない(on = false)。
import 'package:flame_audio/flame_audio.dart';

/// モンスターごとの音(defs の表に足すほどでもないのでここに)。
const Map<String, String> kAtkSfx = {
  'slime': 'mon_slime_hit',
  'bat': 'mon_bat_screech',
  'goblin': 'mon_goblin_stab',
  'spirit': 'mon_spirit_splash',
  'troll': 'mon_troll_slam',
  'wolf': 'wolf_pounce',
  'wolf_black': 'wolf_pounce',
  'wolf_alpha': 'wolf_pounce',
};
const Map<String, String> kDieSfx = {
  'slime': 'mon_slime_die',
  'bat': 'mon_bat_die',
  'goblin': 'mon_goblin_die',
  'spirit': 'mon_spirit_die',
  'troll': 'mon_troll_die',
  'wolf': 'wolf_yelp',
  'wolf_black': 'wolf_yelp',
  'wolf_alpha': 'wolf_die',
};

class Sfx {
  Sfx._();

  static bool on = false;
  static final Map<String, int> _last = {};
  static AudioPlayer? _fire, _crickets, _rain;
  static double _fireVol = -1;

  static Future<void> init() async {
    if (!on) return;
    FlameAudio.updatePrefix('assets/sfx/');
  }

  /// 1 回鳴らす。同じ音は 60ms 以内に重ねない(斬撃の連打で割れないように)。
  static void play(String name, {double vol = 0.6}) {
    if (!on) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - (_last[name] ?? 0) < 60) return;
    _last[name] = now;
    FlameAudio.play('$name.wav', volume: vol).then((_) {}, onError: (_) {});
  }

  static Future<void> startLoops({bool rain = false}) async {
    if (!on) return;
    try {
      _fire ??= await FlameAudio.loop('nat_fire_loop.wav', volume: 0.3);
      _crickets ??= await FlameAudio.loop('nat_crickets_loop.wav', volume: 0.22);
      if (rain) _rain ??= await FlameAudio.loop('nat_rain_loop.wav', volume: 0.35);
    } catch (_) {}
  }

  /// 火力 0〜100 に合わせて焚き火の音量を変える。
  static void fireVolume(double power) {
    final p = _fire;
    if (p == null) return;
    final v = (0.06 + power / 100 * 0.4).clamp(0.0, 0.5).toDouble();
    if ((v - _fireVol).abs() < 0.02) return; // 毎フレームは送らない
    _fireVol = v;
    p.setVolume(v).then((_) {}, onError: (_) {});
  }

  static Future<void> stopLoops() async {
    for (final p in [_fire, _crickets, _rain]) {
      try {
        await p?.stop();
        await p?.dispose();
      } catch (_) {}
    }
    _fire = _crickets = _rain = null;
    _fireVol = -1;
  }
}

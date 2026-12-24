// 5 晩の通し(段階 2)の台本と数値。調整はここ(未確認の既定値。遊んで直す)。
// 1 晩の長さや薪の数値は night_defs.dart、敵・火力は defs.dart。

import 'night_defs.dart';

/// 1 晩ぶんの中身。
class NightSpec {
  const NightSpec({
    required this.title,
    required this.bands,
    this.howlAt = const [],
    this.alphaLast = false,
    this.packSize = kPackSize,
    this.rain = false,
    this.bossAt,
  });
  final String title;
  final List<SpawnBand> bands;
  /// 遠吠えの時刻(秒)。
  final List<double> howlAt;
  /// 最後の群れに長がいる。
  final bool alphaLast;
  final int packSize;
  /// 雨(火が早く減る)。
  final bool rain;
  /// 大型トロルが出る時刻(秒)。
  final double? bossAt;
}

const List<NightSpec> kNights = [
  NightSpec(title: '影が 這い出す', howlAt: [80], packSize: 2, bands: [
    SpawnBand(4, 118, 6.0, {'slime': 1}),
    SpawnBand(60, 118, 9.0, {'slime': 1}),
  ]),
  NightSpec(title: '羽音が 近づく', howlAt: [60], bands: [
    SpawnBand(4, 118, 6.0, {'slime': 1}),
    SpawnBand(14, 118, 6.5, {'bat': 1}),
    SpawnBand(75, 118, 6.0, {'slime': 2, 'bat': 1}),
  ]),
  NightSpec(title: '盾を もつ者', howlAt: [70], bands: [
    SpawnBand(4, 118, 6.5, {'slime': 2, 'bat': 1}),
    SpawnBand(16, 118, 9.0, {'goblin': 1}),
    SpawnBand(75, 118, 5.0, {'slime': 2, 'bat': 2, 'goblin': 1}),
  ]),
  NightSpec(title: '雨の夜', rain: true, bands: [
    SpawnBand(4, 118, 6.5, {'slime': 2, 'bat': 1}),
    SpawnBand(12, 118, 12.0, {'spirit': 1}),
    SpawnBand(60, 118, 7.0, {'slime': 2, 'goblin': 1, 'spirit': 1}),
  ]),
  NightSpec(title: '森の主', howlAt: [30, 90], alphaLast: true, bossAt: 55, bands: [
    SpawnBand(4, 118, 6.0, {'slime': 3, 'bat': 2}),
    SpawnBand(20, 118, 10.0, {'goblin': 2, 'spirit': 1}),
    SpawnBand(80, 118, 5.0, {'slime': 3, 'bat': 2, 'goblin': 2}),
  ]),
];

/// 雨の夜の火の減り方の倍率。
const double kRainDecayMul = 1.8;

// ---- 昼 ----
const double kDaySec = 40;
/// 昼は薪がたくさん見つかる。
const double kDayWoodEvery = 2.5;
const int kDayWoodMax = 6;

// ---- 罠 ----
enum TrapKind { spike, fire, ward }

class TrapDef {
  const TrapDef(this.name, this.cost, this.radius, this.every, this.dmg, this.uses);
  final String name;
  /// 置くのに使う薪。
  final int cost;
  /// 効く範囲(px)。
  final double radius;
  /// 次に効くまで(秒)。
  final double every;
  final int dmg;
  /// 効ける回数。使い切ると消える。
  final int uses;
}

const Map<TrapKind, TrapDef> kTraps = {
  TrapKind.spike: TrapDef('棘の罠', 1, 10, 1.6, 2, 8),
  TrapKind.fire: TrapDef('火の罠', 3, 20, 1.2, 1, 24),
  TrapKind.ward: TrapDef('結界石', 3, 30, 0.5, 0, 160),
};
/// 結界石の中のモンスターの速さの倍率。
const double kWardSlow = 0.45;
const int kMaxTraps = 8;
/// 焚き火・他の罠からこれだけ離して置く(px)。
const double kTrapMinFromFire = 24, kTrapMinGap = 14;

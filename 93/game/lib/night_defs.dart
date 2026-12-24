// 1 晩の台本。調整はここだけ(未確認の既定値。遊んで直す)。
// モンスター・火力の数値は defs.dart、ここは「いつ何が出るか」。

/// 夜の長さ(秒)。これだけ火を守れば夜明け(勝ち)。
const double kNightSec = 120;

/// 出現の帯。from〜to 秒のあいだ、every 秒ごとに mix(名前→重み)から n 体。
class SpawnBand {
  const SpawnBand(this.from, this.to, this.every, this.mix, {this.n = 1});
  final double from, to, every;
  final int n;
  final Map<String, int> mix;
}

/// 画面にいるモンスターの上限(多すぎて遊べなくならないように)。
const int kMaxMonsters = 14;

/// 遠吠えから群れが走ってくるまでの秒と、群れの既定の数。晩ごとの時刻は campaign_defs.dart。
const double kHowlDelay = 4.0;
const int kPackSize = 3;

/// 光る木(薪の補給)。最初の 1 本は kWoodFirst 秒、以後 kWoodEvery 秒ごと。
const double kWoodFirst = 5, kWoodEvery = 10;
const int kWoodMaxOnGround = 3;
/// 光る木は焚き火から少なくともこの距離の暗がりにある(px)。
const double kWoodMinFromFire = 70;
/// 薪 1 本で戻る火力。
const double kWoodFeed = 15;
/// 待っているほうの仲間が、火力がこれを下回ると薪をくべる。
const double kAutoFeedBelow = 28;

/// 夜明けの結果の評価(倒した数・火力の最低)。
String rankOf(double minFire, int kills) {
  if (minFire >= 40 && kills >= 30) return '火守の名人';
  if (minFire >= 20) return '立派な火守';
  return 'ぎりぎりの夜明け';
}

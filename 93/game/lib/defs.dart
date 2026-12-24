// 数値・名前・表はここに集める(調整はこのファイルだけ)。chars.md の写し。
// 未確認の数値は既定。遊んで直す。

/// 仮想解像度(1 ドット = 4px で出す)。
const double kViewW = 320, kViewH = 180;

/// 世界の広さ(仮想 px)。焚き火は中央。
const double kWorldW = 480, kWorldH = 270;

/// 絵の下から何マス上が足元か。
const int kFootFromBottom = 3;

/// 動きの状態。
enum AState { idle, move, run, attack, hurt, die, cast, howl }

/// 向きの扱い。
/// human = 前・後ろ・横(右向き、左は反転)。 side = 横(右向き)だけ。 wolf5 = 斜め視点 5 方向(西は東の反転)。
enum DirMode { human, side, wolf5 }

/// 動き名の既定。AState → ファイル名の動き部分。
const Map<AState, String> kAnimBase = {
  AState.idle: 'idle',
  AState.move: 'move',
  AState.run: 'move',
  AState.attack: 'attack',
  AState.hurt: 'hurt',
  AState.die: 'die',
  AState.cast: 'cast',
  AState.howl: 'howl',
};

/// 1 体の見た目と数値。
class ActorDef {
  const ActorDef({
    required this.id,
    required this.dirMode,
    required this.bodyR,
    required this.hp,
    required this.speed,
    this.sheet,
    this.anims = const {},
    this.hitFrame = const {},
    this.flying = false,
    this.flyHeight = 0,
    this.atk = 1,
  });

  /// ファイル名の頭(`hero_walk.png` なら hero)。
  final String id;
  final DirMode dirMode;
  /// 体の当たり半径(px)。
  final double bodyR;
  final int hp;
  final double speed;
  /// 絵のファイル名の頭が id と違うとき(狼の色違いなど)。
  final String? sheet;
  /// kAnimBase を上書きする動き名。
  final Map<AState, String> anims;
  /// 当たりが出るコマ(1 始まり)。動き名ごと。
  final Map<AState, int> hitFrame;
  final bool flying;
  final double flyHeight;
  final int atk;

  String get file => sheet ?? id;
  String animName(AState s) => anims[s] ?? kAnimBase[s]!;
}

// ---- 人(パーティ) ----
const heroDef = ActorDef(
  id: 'hero', dirMode: DirMode.human, bodyR: 5, hp: 8, speed: 70,
  anims: {AState.move: 'walk', AState.run: 'walk', AState.die: 'ko', AState.cast: 'attack'},
  hitFrame: {AState.attack: 3},
);
const mageDef = ActorDef(
  id: 'mage', dirMode: DirMode.human, bodyR: 5, hp: 5, speed: 62,
  anims: {AState.move: 'walk', AState.run: 'walk', AState.die: 'ko'},
  hitFrame: {AState.attack: 2, AState.cast: 3},
);

/// 勇者のダッシュ・剣。
const double kHeroDashSpeed = 140, kHeroDashSec = 0.15, kSwordLen = 22, kSwordArcCos = 0.0;

/// 魔法。魔法使いは 1 つ装備(既定は光線)。
enum Magic { barrier, beam, heal, inferno }
const Magic kDefaultMagic = Magic.beam;
const double kBeamLen = 96, kBeamHalfW = 6, kMagicCooldown = 1.2, kHealAmount = 2;

// ---- 大技(溜め → 発動 → 後隙。溜めの間に殴られると潰れる。後隙の間は動けない) ----
/// 勇者の回転斬り(K)。自分のまわり全部を斬る。damage = 攻撃力 × kSpinDmgMul。
const double kSpinWind = 0.55, kSpinAct = 0.32, kSpinRecover = 0.7, kSpinRadius = 40, kSpinCd = 6;
const int kSpinDmgMul = 4;
/// 回転斬りは盾ごと砕く(true = 盾の防ぎを無視する)。
const bool kSpinBreaksShield = true;
/// 魔法使いの灼熱(K、E で選ぶ)。前方の中心 kInfernoReach 先に、半径 kInfernoRadius の爆炎。
const double kInfernoWind = 0.95, kInfernoRecover = 0.8, kInfernoRadius = 46, kInfernoReach = 58, kInfernoCd = 7;
const int kInfernoDmgMul = 5;
/// 大技で当てた敵を押しのける距離(px)。
const double kSkillKnock = 8;

// ---- モンスター ----
enum Aim { fire, human }

class MonsterDef {
  const MonsterDef({
    required this.actor,
    required this.name,
    required this.aim,
    required this.attackFire,
    required this.attackHuman,
    required this.reach,
    this.lightSlow = 1.0,
    this.zigzag = 0,
    this.shield = false,
    this.weakBack = false,
    this.exp = 1,
    this.dropWood = 0,
  });
  final ActorDef actor;
  final String name;
  final Aim aim;
  /// 火への攻撃(火力の減り)・人への攻撃(HP の減り)。
  final double attackFire;
  final int attackHuman;
  /// 攻撃を始める距離(中心から、px)。
  final double reach;
  /// 光の中での速さの倍率。
  final double lightSlow;
  /// ジグザグの横揺れの大きさ(px)。
  final double zigzag;
  /// 前からの剣を防ぐ。
  final bool shield;
  /// 背中が弱点(会心 ×3)。
  final bool weakBack;
  final int exp;
  /// 薪を落とす確率(0〜1)。
  final double dropWood;
}

const slimeDef = MonsterDef(
  actor: ActorDef(id: 'slime', dirMode: DirMode.side, bodyR: 7, hp: 2, speed: 22,
      hitFrame: {AState.attack: 2}),
  name: '影スライム', aim: Aim.fire, attackFire: 3, attackHuman: 1, reach: 14, lightSlow: 0.5,
  exp: 1, dropWood: 0.10,
);
const batDef = MonsterDef(
  actor: ActorDef(id: 'bat', dirMode: DirMode.side, bodyR: 6, hp: 1, speed: 60,
      hitFrame: {AState.attack: 2}, flying: true, flyHeight: 12),
  name: 'コウモリ', aim: Aim.human, attackFire: 1, attackHuman: 1, reach: 14, zigzag: 14,
  exp: 1,
);
const goblinDef = MonsterDef(
  actor: ActorDef(id: 'goblin', dirMode: DirMode.side, bodyR: 7, hp: 4, speed: 30,
      hitFrame: {AState.attack: 3}),
  name: '盾ゴブリン', aim: Aim.fire, attackFire: 3, attackHuman: 2, reach: 18, shield: true,
  exp: 2, dropWood: 0.30,
);
const spiritDef = MonsterDef(
  actor: ActorDef(id: 'spirit', dirMode: DirMode.side, bodyR: 7, hp: 3, speed: 20,
      anims: {AState.attack: 'cast'}, hitFrame: {AState.attack: 3}, flying: true, flyHeight: 6),
  name: '水の精', aim: Aim.fire, attackFire: 15, attackHuman: 0, reach: 40,
  exp: 2,
);
const trollDef = MonsterDef(
  actor: ActorDef(id: 'troll', dirMode: DirMode.side, bodyR: 16, hp: 20, speed: 14,
      hitFrame: {AState.attack: 4}),
  name: 'トロル', aim: Aim.fire, attackFire: 10, attackHuman: 4, reach: 40, weakBack: true,
  exp: 10, dropWood: 1.0,
);

/// 狼(斜め視点 5 方向)。run は速い、move=prowl は光の縁をうろつく。
const _wolfAnims = {AState.move: 'prowl', AState.run: 'run', AState.attack: 'pounce'};
const wolfDef = MonsterDef(
  actor: ActorDef(id: 'wolf', dirMode: DirMode.wolf5, bodyR: 8, hp: 3, speed: 25,
      anims: _wolfAnims, hitFrame: {AState.attack: 3}),
  name: '狼', aim: Aim.fire, attackFire: 4, attackHuman: 2, reach: 26, exp: 2,
);
const wolfBlackDef = MonsterDef(
  actor: ActorDef(id: 'wolf_black', dirMode: DirMode.wolf5, bodyR: 8, hp: 2, speed: 25,
      anims: _wolfAnims, hitFrame: {AState.attack: 3}),
  name: '黒狼', aim: Aim.fire, attackFire: 4, attackHuman: 2, reach: 26, exp: 2,
);
const wolfAlphaDef = MonsterDef(
  actor: ActorDef(id: 'wolf_alpha', dirMode: DirMode.wolf5, bodyR: 11, hp: 8, speed: 25,
      anims: _wolfAnims, hitFrame: {AState.attack: 3}),
  name: '群れの長', aim: Aim.fire, attackFire: 6, attackHuman: 3, reach: 32, exp: 6,
);

/// 狼が走るときの速さ(prowl は actor.speed)。黒は速い。
const Map<String, double> kWolfRunSpeed = {'wolf': 50, 'wolf_black': 70, 'wolf_alpha': 50};

const Map<String, MonsterDef> kMonsters = {
  'slime': slimeDef,
  'bat': batDef,
  'goblin': goblinDef,
  'spirit': spiritDef,
  'troll': trollDef,
  'wolf': wolfDef,
  'wolf_black': wolfBlackDef,
  'wolf_alpha': wolfAlphaDef,
};

// ---- 火と光 ----
const double kFireStart = 80, kFireMax = 100, kFireDecayPerSec = 0.6;
/// 火力 → 光の半径(px)。段ごと。
const List<(double power, double radius)> kLightSteps = [
  (0, 40), (15, 70), (40, 100), (75, 130),
];
/// 火力がこれ以上のとき、光の中のモンスターは怯む(足が遅くなる)。
const double kScareFire = 75, kScareSlow = 0.6;
/// 狼が光の縁で止まって唸る幅(px)。
const double kWolfEdge = 10;
/// 光の縁での唸り時間(秒)。
const double kWolfGrowlSec = 1.5;
/// 狼の飛びかかり: 始める距離に足す分(px)と、跳ぶ速さ(px/秒)。
const double kPounceLunge = 30, kPounceSpeed = 80;

// ---- レベル ----
/// レベル n → n+1 に要る経験値。
int expToNext(int level) => 3 + level * 2;
/// レベル 1 に足す倍率(HP・攻撃・魔法の効果)。
double levelScale(int level) => 1 + (level - 1) * 0.12;

// ---- ヒットの見た目 ----
const double kHitStopSec = 0.05;
/// 被弾後の無敵(秒)。人は長く(点滅)、モンスターは 1 振りの二重当たりを防ぐだけ。
const double kInvulnSec = 0.8, kMonsterInvulnSec = 0.15;
const double kHurtStunSec = 0.35;

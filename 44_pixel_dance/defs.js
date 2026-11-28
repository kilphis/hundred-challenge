// defs.js — 中身(キャラ2人 × ポーズ2つ)。仕組みは sprite.js。
// 座標は 48x48 の連続座標(ピクセル x の中心は x+0.5)。中心線は x=24。
// 3px 幅の手足は中心を .5 に置くと左右対称になる。

const CHARS = {
  A: {
    name: 'A: ロングヘア / プリーツ',
    pal: {
      skin: 0xf6d3b8, blush: 0xf09a9a, eye: 0x6a4030, lash: 0x2a1a18, mouth: 0xb8504a,
      hair: 0x7a4a2c, hairHi: 0xb8875a,
      top: 0xf4f1ea, sleeve: 0xf4f1ea, collar: 0xf4f1ea, ribbon: 0xd23a48,
      skirt: 0xc8414b, band: 0x8c2a33, legs: 0xffffff, shoes: 0x5a3424,
    },
    hair: 'long', bangs: 'side', sleeves: 'short', legwear: 'socks',
    ribbon: true, buttons: false,
    skirt: { len: 10, flare: 5, style: 'pleat', folds: 7, hemBand: false },
  },
  B: {
    name: 'B: ボブ+サイドポニー / フレア',
    pal: {
      skin: 0xf3c9a8, blush: 0xee8f8f, eye: 0x34508a, lash: 0x1a1a26, mouth: 0xb04848,
      hair: 0x2e2a36, hairHi: 0x6a6684,
      top: 0x2f3f6e, sleeve: 0x2f3f6e, collar: 0xf4f1ea, ribbon: 0xe8b43a,
      skirt: 0xe0a83a, band: 0x9a6a1a, legs: 0x2a2a34, shoes: 0xb23a3a,
    },
    hair: 'bob', bangs: 'straight', sleeves: 'long', legwear: 'tights',
    ribbon: false, buttons: true,
    skirt: { len: 8, flare: 8, style: 'flare', folds: 5, hemBand: true },
  },
};

// 髪型 = 数字の組。キャラは hair / bangs の名前で引くか、hairP に数字を直接持つ(C の欄はこちら)。
const HAIR_PRESETS = {
  long: { back: { len: 21, width: 7.6, spread: 0.8, tips: 3 },
          tail: { count: 0, side: -1, rootY: -5, len: 15, thick: 2.3 },
          side: { len: 9, thick: 1.4 } },
  bob:  { back: { len: 6, width: 8, spread: 0, tips: 0 },
          tail: { count: 1, side: -1, rootY: -5, len: 15, thick: 2.3 },
          side: { len: 3, thick: 1.8 } },
};
const BANGS_PRESETS = {
  side:     { base: -3, slope: 0.4, jag: 1, period: 1 },
  straight: { base: -1, slope: 0,   jag: 1, period: 3 },
};

const POSES = {
  a: {
    name: 'a: 気をつけ',
    head: { x: 24, y: 11 }, look: 0, mouth: 'line',
    shL: { x: 19, y: 22 }, elL: { x: 16.5, y: 28 }, hdL: { x: 16.5, y: 33 },
    shR: { x: 29, y: 22 }, elR: { x: 31.5, y: 28 }, hdR: { x: 31.5, y: 33 },
    waist: { x: 24, y: 29, w: 4 },
    hipL: { x: 21.5, y: 35 }, knL: { x: 21.5, y: 41 }, ftL: { x: 21.5, y: 45 },
    hipR: { x: 26.5, y: 35 }, knR: { x: 26.5, y: 41 }, ftR: { x: 26.5, y: 45 },
    sway: 0, hairSway: 0,
  },
  b: {
    name: 'b: 歩きながら手をふる',
    head: { x: 25, y: 11 }, look: 1, mouth: 'open',
    shL: { x: 20, y: 22 }, elL: { x: 17, y: 27 }, hdL: { x: 15.5, y: 31 },
    shR: { x: 30, y: 22 }, elR: { x: 34.5, y: 18 }, hdR: { x: 35.5, y: 12.5 },
    waist: { x: 25, y: 29, w: 4 },
    hipL: { x: 22.5, y: 35 }, knL: { x: 20.5, y: 40.5 }, ftL: { x: 18.5, y: 45 },
    hipR: { x: 27.5, y: 35 }, knR: { x: 28.5, y: 40.5 }, ftR: { x: 30.5, y: 44 },
    sway: -2.5, hairSway: -2,
  },
  c: {
    name: 'b: 歩きながら手をふる',
    head: { x: 25, y: 11 }, look: 1, mouth: 'open',
    shL: { x: 20, y: 22 }, elL: { x: 17, y: 27 }, hdL: { x: 15.5, y: 31 },
    shR: { x: 30, y: 22 }, elR: { x: 34.5, y: 18 }, hdR: { x: 35.5, y: 12.5 },
    waist: { x: 25, y: 29, w: 4 },
    hipL: { x: 22.5, y: 35 }, knL: { x: 20.5, y: 40.5 }, ftL: { x: 18.5, y: 45 },
    hipR: { x: 27.5, y: 35 }, knR: { x: 28.5, y: 40.5 }, ftR: { x: 30.5, y: 44 },
    sway: -2.5, hairSway: -2,
  },
};

// ダンス: 8コマを順に切り替える(補間しない)。B はこれを左右反転して使う。
// 腕は [肩→肘の角度, 肘→手の角度](0=真下, 90=真横, 180=真上、外向きが正)
// 脚は [持ち上げ 0..1, 外へ開く 0..1]。sx/dy は体ごとのずれ(整数px)、sway/hair はスカート・髪の揺れ
const DANCE = {
  fps: 6,
  frames: [
    { sx: 0,  dy: 1, L: [20, 10],   R: [160, 170], legL: [0, 0],   legR: [1, 0],   sway: 1,  hair: 1,  look: 0,  mouth: 'open' },
    { sx: -1, dy: 0, L: [90, 140],  R: [120, 160], legL: [0, 0],   legR: [0.4, 0], sway: 2,  hair: 2,  look: -1, mouth: 'open' },
    { sx: -1, dy: 1, L: [160, 170], R: [20, 10],   legL: [1, 0],   legR: [0, 0],   sway: -1, hair: -1, look: -1, mouth: 'open' },
    { sx: 0,  dy: 0, L: [130, 160], R: [130, 160], legL: [0, 0],   legR: [0, 0],   sway: -2, hair: -2, look: 0,  mouth: 'line' },
    { sx: 1,  dy: 1, L: [80, 165],  R: [80, 165],  legL: [0, 1],   legR: [0, 1],   sway: 0,  hair: -1, look: 1,  mouth: 'open' },
    { sx: 1,  dy: 0, L: [90, 95],   R: [15, 5],    legL: [0, 1],   legR: [0, 0],   sway: -2, hair: -2.5, look: 1, mouth: 'open' },
    { sx: 0,  dy: 1, L: [45, -70],  R: [45, -70],  legL: [0, 0],   legR: [0, 0],   sway: 1.5, hair: 2, look: 0,  mouth: 'line' },
    { sx: 0,  dy: 0, L: [155, 175], R: [155, 175], legL: [0.7, 0], legR: [0, 0],   sway: 0.5, hair: 1, look: 0,  mouth: 'open' },
  ],
};

// 走り: 6コマ(2歩)。向きは run.js が yaw で回す。角度は「体の横から見た」角度(0=真下、+=前へ)。
// 脚 [もも, ひざの曲げ(後ろへ)]、腕 [上腕, ひじの曲げ(前へ)]。dy は上下のはずみ、sway/hair は左右の揺れ
const RUN = {
  fps: 10,
  frames: [
    { legL: [-35, 80], legR: [35, 15],  armL: [28, 75],  armR: [-28, 75], dy: 0,  sway: 0.5,  hair: 0.5 },
    { legL: [0, 110],  legR: [15, 25],  armL: [0, 75],   armR: [-12, 75], dy: 1,  sway: 1,    hair: 1 },
    { legL: [45, 80],  legR: [-15, 35], armL: [-36, 75], armR: [12, 75],  dy: -1, sway: 0.5,  hair: 0.5 },
    { legL: [35, 15],  legR: [-35, 80], armL: [-28, 75], armR: [28, 75],  dy: 0,  sway: -0.5, hair: -0.5 },
    { legL: [15, 25],  legR: [0, 110],  armL: [-12, 75], armR: [0, 75],   dy: 1,  sway: -1,   hair: -1 },
    { legL: [-15, 35], legR: [45, 80],  armL: [12, 75],  armR: [-36, 75], dy: -1, sway: -0.5, hair: -0.5 },
  ],
};

/* 机の上の3D版の雰囲気3案。色・光・カメラ・小道具の数値はここだけ見れば調整できる。
   座標は机の面が y=0、手前が +z。紙は幅 2.4 × 高さ 1.5。 */
export const PAPER = { w: 2.4, h: 1.5 };

export const PRESETS = {
  /* 案1 昼の窓明かり: 明るい木机に窓の格子の光だけが落ちる(既定) */
  day: {
    name: '昼の窓明かり',
    bg: '#e9e2d3', fog: ['#e9e2d3', 9, 22], exposure: 1.05,
    wood: { base: '#b98d5c', grain: '#8e6638', joint: '#7a5530' },
    ambient: { color: '#fff3dc', i: .85 },
    hemi: { sky: '#fff6e6', ground: '#c9a97c', i: .55 },
    key: { kind: 'spot', color: '#fff0d0', i: 95, pos: [-3.4, 5.2, 2.2], look: [0, 0, 0], angle: .42, penumbra: .35, gobo: 'window' },
    fill: null,
    cam: { fov: 38, far: { pos: [0, 2.5, 3.0], look: [0, 0, .1] } },
    paperPose: { x: 0, z: .1, yaw: .1 },
    props: ['mug'],
  },
  /* 案2 夜の卓上ランプ: 暗い部屋、ランプの円錐の光だけ */
  lamp: {
    name: '夜の卓上ランプ',
    bg: '#080b12', fog: ['#080b12', 8, 22], exposure: 1.0,
    /* 部屋: 机は奥の壁に付けてあり、壁に窓がある。窓の格子の月明かりが机に落ちるので、暗くても「机の上」と分かる */
    room: { wallZ: -2.6, deskDepth: 7.6, wall: '#3a4766', win: { x: 1.0, y: 1.5, w: 2.0, h: 1.25 } },
    wood: { base: '#4a3220', grain: '#2c1c10', joint: '#1c110a' },
    ambient: { color: '#2a3550', i: .35 },
    hemi: null,
    key: { kind: 'spot', color: '#ffc884', i: 120, pos: [-1.5, 2.3, -.1], look: [.1, 0, .2], angle: .62, penumbra: .75 },
    fill: { color: '#ff9a4a', i: 5, pos: [-1.5, 1.6, -.1], dist: 5 },
    cam: { fov: 42, far: { pos: [.3, 1.7, 3.6], look: [0, .45, -.2] } },
    paperPose: { x: .1, z: .2, yaw: -.08 },
    holdLight: { color: '#ffd9a0', i: 7, pos: [-1.0, 1.9, 2.8], dist: 7 }, // 手に取ったとき、紙が暗がりに入らないよう手前から足す光
    props: ['lamp', 'mug', 'books', 'pen'],
    /* 暗い卓上から始める: 最初はランプが消えていて、手紙をクリックするとついて手に取る。
       消えている間の環境光・窓からの月明かり・案内の文はここ。ランプがつく時間は LAMP_ON_SEC、つき終わるまで待つ時間は LIFT_DELAY */
    dark: { ambient: 3, ambientColor: '#7a88b0', moon: { color: '#8aa4d8', i: 20, pos: [1.0, 1.5, -2.45], look: [-.2, 0, .3], angle: .5, penumbra: .3 }, bulbOff: '#2a2118', hint: '暗い机に、手紙が1通。クリックすると、ランプをつけて読めます' },
  },
  /* 案3 封筒から出したばかり: 夕方の斜めの光、開いた封筒が脇にある */
  envelope: {
    name: '封筒から出したばかり',
    bg: '#d8cdbd', fog: ['#d8cdbd', 8, 20], exposure: 1.0,
    wood: { base: '#6d4a30', grain: '#472d1b', joint: '#33200f' },
    ambient: { color: '#ffe6c8', i: .6 },
    hemi: { sky: '#ffe9cf', ground: '#7a5a3c', i: .5 },
    key: { kind: 'dir', color: '#ffb877', i: 3.2, pos: [4.5, 2.6, 1.8], look: [0, 0, 0] },
    fill: { color: '#9bb4d8', i: 1.2, pos: [-4, 3, 3], dist: 0, dir: true },
    cam: { fov: 38, far: { pos: [-.2, 2.5, 3.0], look: [.15, 0, 0] } },
    paperPose: { x: -.3, z: .35, yaw: .16 },
    props: ['envelope'],
  },
};
export const DEFAULT_PRESET = 'lamp';
export const LAMP_ON_SEC = 1.1, LIFT_DELAY = .95;   // ランプがつく長さ / クリックから手に取り始めるまで

/* 保存も API も無いときに机の上へ置く見本。View.SAMPLE を使う */
export const HOLD = { dist: 1.0, lift: 1.05, tilt: -.18, look: .22 /* 見回しの最大角(rad) */ };

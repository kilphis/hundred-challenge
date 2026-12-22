// 調整で変わる値はここに集める。仕組み(city/bird/flight/…)は数値を持たない。

export const PLACE = {
  // 東京駅(丸の内駅舎)。度で持つ
  lat: 35.6812, lon: 139.7671,
  // 楕円体高。地面が y=0 になる高さ(東京のジオイド差 約36m + 標高)
  groundHeight: 40,
};
// 座標系: 原点=東京駅、Y上向き、+X=西(丸の内側)、+Z=北

// PLATEAU 配信カタログ(api.plateauview.mlit.go.jp/datacatalog、id=13101_bldg_lod2)から引いた千代田区の 3D Tiles。
// 試験運用で URL は変わりうる。壊れたらカタログを引き直す(CLAUDE.md の手順)。
export const TILESET =
  'https://assets.cms.plateau.reearth.io/assets/28/07d0a1-b6be-46ef-bd87-4f0683b5ef6e/13101_chiyoda-ku_pref_2025_citygml_1_op_bldg_3dtiles_13101_chiyoda-ku_lod2/tileset.json';

// 鳥を中心に、この半径(m)の中だけ街を読み込む。質感つきは1タイル25MB超なので広げると重い
export const CITY = {
  radius: 300,
  errorTarget: 6,
  cacheMaxMB: 1200, cacheMinMB: 900,
  dracoDecoder: 'https://www.gstatic.com/draco/versioned/decoders/1.5.7/',
};

export type Look = {
  id: string; label: string;
  sky: [string, string];      // [天頂, 地平]
  ground: string;             // 建物データに地面が無いので y=0 に敷く平面の色
  fog: string; fogNear: number; fogFar: number;
  sun: string; sunDir: [number, number, number]; sunI: number;
  hemi: [string, string, number];
};

// 切り替えは L キー。A と C は同じ建物データで、空・霧・光だけが違う(再読み込み不要)
export const LOOKS: Look[] = [
  { id: 'A', label: '昼', sky: ['#5b9fe0', '#dcecf8'], ground: '#8f9189',
    fog: '#dcecf8', fogNear: 600, fogFar: 3200,
    sun: '#fff3dc', sunDir: [-0.5, 0.8, 0.35], sunI: 2.8, hemi: ['#cfe6ff', '#8a8579', 1.9] },
  { id: 'C', label: '夕焼け', sky: ['#3c4f8f', '#ffb27a'], ground: '#4e4250',
    fog: '#f2a37c', fogNear: 300, fogFar: 2800,
    sun: '#ff9a5a', sunDir: [0.9, 0.22, -0.3], sunI: 3.2, hemi: ['#9aa8e0', '#6b4a3a', 1.4] },
];

// 鳥の大きさと始まりの位置
export const BIRD = {
  size: 1.4,                                   // 体長(m)。実物の約9倍(街の中で見えるように)
  start: { x: 170, y: 70, z: -90, yawDeg: 90 }, // 丸の内の広場の上、東(駅)向き
};

// 飛び方。Space のリズムでモードが決まる(flight.ts)
export const FLIGHT = {
  g: 9.8,
  vStart: 12, vMax: 34, vMin: 5, vFold: 8,    // m/s。vFold を超えて羽ばたきを止めると翼を畳む
  burstRate: 6.5, flutterRate: 3.2,            // 羽ばたき回数/秒のしきい値(これ以上=バタッ / パタパタ、未満=ゆっくり)
  firstRate: 3.5,                              // 止まっていた後の最初の1回の扱い
  foldDelay: 0.42,                             // 最後の Space からこの秒数で羽ばたきをやめる(=ヒューンへ)
  kick: { burst: 2.2, flutter: 0.85, slow: 0.35 }, // 1回の羽ばたきで増える速度(m/s)
  pitchTarget: { burst: 0.6, flutter: 0.06, slow: -0.15, glideFold: -0.42, glideOpen: -0.1, stall: -1.0 }, // 進む向きの上下角(rad)
  wingUp: 0.8, wingDown: -0.65,                // 羽ばたきの上げ切り・打ち下ろしの角(rad)
  pitchInput: 0.5,                             // W/S で足す角(rad)
  pitchRate: 3.0,                              // 上下角が目標に追いつく速さ(1/秒)
  drag: { open: 0.35, folded: 0.03 },
  turnRate: 1.7, bankPerTurn: 0.55,            // A/D の旋回(rad/秒)、傾き
  groundClear: 1.2, ceiling: 320,
};

export const CAMERA = {
  distMin: 3.4, distMax: 5.4, height: 1.3, follow: 5.5,
  fovMin: 62, fovMax: 78, near: 0.15, far: 12000,
};

// 調整で変わる数値・色・文言はここに集める(仕組みは他のファイル)

/** 地図の大きさ(SVG の viewBox) */
export const MAP = { w: 1200, h: 800, margin: 70 };

/** 街の作り方 */
export const TOWN = {
  cities: 30, // 最初の都市数
  minCities: 5,
  maxCities: 120,
  minGap: 46, // 家どうしの最小距離
  fields: 70, // 畑(ボロノイの区画)の数
  trees: 140,
  ponds: 2,
};

/** 色。UI のアクセントは色相 --h 1つから */
export const HUE = 28; // 夕方の橙。UI の光・ボタン
export const PALETTE = {
  fields: ["#9cc56b", "#b5d27a", "#86b660", "#d8cf7a", "#c9b66a", "#a7c97a", "#e0d690"],
  hedge: "#5f8a45",
  pond: "#6fb3c9",
  pondRim: "#d8eef2",
  treeDark: "#3f7a3d",
  treeLight: "#6fae55",
  wall: ["#f6ead2", "#f3dcc4", "#e9e4d6", "#f7e2b8"],
  roof: ["#d0563f", "#3f6fa8", "#e08a3c", "#6c8f4e", "#8f5a9e", "#c94f6d"],
  path: "#8a6136",
  pathEdge: "#f4e6c4",
  trial: "#ffffff",
  pher: "#ffb347",
  suit: "#2f3e5c",
  skin: "#f1c9a5",
  hat: "#1f2533",
  bag: "#7a4a24",
};

/** セールスマンの歩き */
export const WALK = {
  speed: 120, // 1秒に進む距離(地図の単位)
  bobHz: 6, // 上下に揺れる回数/秒
  bobPx: 2.2,
  stayMs: 220, // 家の前で立ち止まる時間
  scale: 1.6, // 見た目の大きさ
};

/** 各アルゴリズムの数値 */
export const ALGO = {
  sa: { t0Ratio: 0.5, tMinRatio: 0.0005, movesPerCity: 5000 }, // 初期温度 = 平均距離×t0Ratio。冷える速さは 都市数×movesPerCity 手で tMin に届くように
  ga: { pop: 120, tour: 5, mutate: 0.25, elite: 4, maxGen: 1500, stall: 300 },
  aco: { alpha: 1, beta: 3, rho: 0.12, q: 1, iters: 250, elite: 2 },
};

/** 1フレームに進める手数(速さスライダーの 1〜10 に対応) */
export const STEPS_PER_FRAME = {
  nn2opt: [1, 2, 4, 8, 16, 40, 100, 300, 1000, 5000],
  sa: [20, 60, 150, 400, 1000, 2500, 6000, 15000, 40000, 100000],
  ga: [1, 1, 1, 2, 3, 5, 8, 15, 30, 60],
  aco: [1, 1, 1, 1, 2, 3, 5, 8, 15, 30],
};
/** 速さ 1〜3 は数フレームに1手(ゆっくり見る用) */
export const FRAME_SKIP = [12, 6, 3, 1, 1, 1, 1, 1, 1, 1];

export type AlgoId = "nn2opt" | "sa" | "ga" | "aco";
export const ALGO_NAMES: Record<AlgoId, string> = {
  nn2opt: "最近傍 + 2-opt",
  sa: "焼きなまし法",
  ga: "遺伝的アルゴリズム",
  aco: "蟻コロニー最適化",
};
export const ALGO_NOTES: Record<AlgoId, string> = {
  nn2opt: "近い家へ順に歩いて道を作り、交差した2本の道をほどき直して短くする。",
  sa: "道の一部を逆向きにする。悪くなっても温度が高いうちは受け入れ、冷えるほど頑固になる。",
  ga: "道を個体にして、親2人から順番を受け継ぎ、ときどき突然変異。短い道ほど子を残す。",
  aco: "蟻が家々を巡ってフェロモンを残す。短い巡回ほど濃く残り、次の蟻が寄ってくる。",
};

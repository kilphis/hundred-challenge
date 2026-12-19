// 調整値はここに集める
export const LIMITS = {
  bodyBytes: 1800 * 1000, // 本文(JSON 文字列)の最大サイズ。手書き画像込み。D1 の1値の上限 2MB より下
  maxPieces: 400,         // 切れ端の数
  coordMin: -50, coordMax: 200,   // x,y(台紙座標。台紙は 100 x 62.5)
  kMin: 0.2, kMax: 30,    // 大きさ(2本指で 30 まで)
  drMin: -180, drMax: 180,// 追加の傾き(度)
  vMax: 999,              // 版番号
  pullMax: 1000,
  pullKeys: 400,
  intMax: 1e9,
  pwMin: 4, pwMax: 100,
  imgsMax: 80,            // 手書き画像の枚数
  imgBytes: 120 * 1000,   // 手書き画像1枚(dataURL)の最大
};
export const WALL_COUNT = 40;     // 壁に出す件数
export const ID_LEN = 8;          // URL の id の長さ
export const ID_CHARS = 'abcdefghjkmnpqrstuvwxyz23456789'; // 紛らわしい字を除く
export const PBKDF2_ITER = 100000; // Workers の上限は 100000
export const BODY_ENV_LIMIT = 1900 * 1000; // リクエスト全体の上限(JSON 外枠込み)

// 公開時の設定
// GitHub Pages に置いた静的コピーからも API を呼べるようにする(CORS)。同じオリジンからの呼び出しには関係しない
export const CORS_ORIGINS = ['https://kilphis.github.io'];
// 回数制限は wrangler.toml の [[ratelimits]](IP ごと・60秒あたり)。ここでは対象だけ決める
//   WRITE_LIMIT: 書き置く・上書き   PW_LIMIT: パスワード付きの版の閲覧(総当たり対策)

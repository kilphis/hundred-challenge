// 調整で変わる数値はここに集める(単位は m と秒)
export const TICK = 1 / 30
export const FIELD = { hw: 20, hh: 13 }          // コートの半分の幅と奥行き
export const MAX_PLAYERS = 10                    // CPU 込み
export const MAX_HUMANS = 8

export const PLAYER = {
  r: 0.55, speed: 6.8, accel: 45, lives: 3,
  chargeSlow: 0.6,                               // 溜めている間の速さ
  hurtInv: 1.3, knock: 7,                        // 当たったあとの無敵時間と押し出し
  dashSpeed: 15, dashTime: 0.2, dashCd: 1.5,     // よけ(この間は当たらない)
  trapTime: 0.3, trapCd: 0.9, trapReach: 1.5,    // トラップ(正面の球を足で止めて奪う)
  trapCone: 0.35,                                // 正面とみなす範囲(cos)
}

export const BALL = {
  r: 0.35, drag: 0.75, roll: 2.2, bounce: 0.78,  // 減速(割合と定数)と壁の反発
  live: 8,                                       // これより速い球だけが当たる
  kickMin: 12, kickMax: 25, chargeTime: 0.8,
  pickup: 1.05,                                  // この距離で足元に収まる
}

export const ZONE = { start: 24, end: 7, from: 20, to: 80 }  // 狭くなる円(半径と開始・終了の秒)
export const ballCount = (players) => Math.max(4, Math.ceil(players * 0.8))
export const COUNTDOWN = 3
export const RESULT_TIME = 6
export const COLORS = ['#ff5a5f', '#2f9bff', '#ffc21f', '#34c759', '#af52de', '#ff8a00', '#00c2b8', '#ff5fb7', '#8d6e63', '#607d8b']
export const BOT_NAMES = ['ハル', 'ソラ', 'ミナト', 'リク', 'アオイ', 'ユウ', 'カイ', 'ヒナ', 'レン']

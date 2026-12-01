// defs.js — 調整で変わる数値・色はここだけ。1=1m、秒。
window.DEFS = {
  // 見た目(mockups.html の案 D)
  LOOK: {
    key: "D", skin: "#fbe4e0", hair: "#3a2050", eye: "#ff3060", top: "#1a1020", sleeve: "#1a1020", skirt: "#1a1020", frill: "#a040ff",
    ribbon: "#a040ff", legs: "#120a18", shoes: "#2a1a30", line: "#0a040e", style: "long", acc: ["horns", "batwings"],
    weapon: "claw", armDir: "front", fx: "#b040ff", fx2: "#ff3080",
  },
  WORLD: { bg: "#0c0414", fog: 0.028, grid: "#6a2aa0", cell: 4, pillarColor: "#2a1838", pillarGlow: "#ff3080" },

  PLAYER: {
    advance: 4.5,        // 自動の進軍(m/s)
    hover: 0.35,         // 浮いている高さ
    fireEvery: 1 / 14,   // 弾幕の間隔(s)
    perShot: 3,          // 1回に出る弾数
    spread: 0.045,       // 弾の広がり(rad)
    jitter: 0.02,
    bulletSpeed: 42, bulletLife: 1.4, bulletDamage: 1, bulletRadius: 0.12,
    corridor: 10,        // 進軍中に左右へ出られる幅(±m)
  },
  SPECIAL: {             // Enter の必殺技: 大きな炎の玉 → 着弾で範囲爆発
    cooldown: 2.0, speed: 30, life: 1.3, radius: 0.45,
    direct: 20, blast: 45, blastRadius: 3.8,
  },
  LOCK: {                // Shift の注目
    range: 28,           // 候補にする距離
    minDist: 5, maxDist: 12,
    strafe: 6.5,         // 左右移動(m/s)
    turn: 8,             // カメラが敵へ向く速さ
    lose: 40,            // これより離れたら外れる
  },
  CAMERA: { dist: 4.2, height: 1.55, shoulder: 0.7, sens: 0.0022, pitchMin: -0.45, pitchMax: 0.75, fov: 0.95 },

  // 敵: hp が「強さ」。Shift は範囲内で hp(最大値) が一番大きい敵を選ぶ
  ENEMIES: {
    imp:    { name: "インプ",       hp: 4,   r: 0.45, core: "#ff6a2a", shell: "#1a0c10", score: 10,  weight: 70, drift: 1.2 },
    knight: { name: "クリスタル騎士", hp: 26,  r: 0.85, core: "#ffb020", shell: "#20140c", score: 60,  weight: 26, drift: 0.5 },
    giant:  { name: "大魔核",       hp: 170, r: 1.7,  core: "#ff2a40", shell: "#180608", score: 400, weight: 4,  drift: 0.2 },
  },
  SPAWN: { active: 16, ahead: [26, 52], spreadX: 11, y: [0.8, 4.2], giantEvery: 70, behind: 7 },

  FX: {
    white: "#ffffff",
    hitSparks: 10, killSparks: 70, giantSparks: 220,
    shake: { hit: 0.0, kill: 0.12, special: 0.3, giant: 0.55 },
    hitstop: { giant: 0.12, special: 0.04 },   // 一瞬ゆっくりにする(秒)
    flashTime: 0.06,                            // 被弾した敵が白く光る時間
  },
};

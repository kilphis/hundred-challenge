// メイクテンの対戦場面(魔法使い)の調整値。数値・色・文言はここだけ。day39 の Theme.swift / DuelView.swift / DuelGame.swift の値を写した。
// 座標は 900×(h) の viewBox。day39 は 900×560 で下の入力欄が 470 から始まるので、場面は上の 480 だけ切り出す。

export const SD = {
  w: 900, h: 480, bgH: 560, // 背景は day39 と同じ 560 まで描く(はみ出しは切れる)
  LX: 200, RX: 700, footY: 400, headY: 230,
  defaultTheme: "paper", // day39 の shots/duel.png の左下(絵本調)
  themeKey: "m10.scene.theme",
  order: ["paper", "night", "ink", "neon"],
  // 時間(ms)。day39 の flightTime 0.85 / hitTime 0.75 / shakeTime 0.5 / burstTime 0.6
  flightMs: 850, shakeMs: 500, burstMs: 600,
  calmRate: 0.25, // html.calm(動きを減らす)のときの時間の倍率
  goneMs: 260, // 合体で消える玉が薄れて取り除かれるまで
  // 数の玉が浮かぶ位置(魔法使いの頭を中心にした相対座標)。枚数ごと。4枚は day39 の orbOffsets
  orbOffsets: {
    4: [[-95, -25], [-50, -105], [45, -115], [100, -35]],
    3: [[-85, -40], [0, -112], [88, -48]],
    2: [[-62, -62], [62, -72]],
    1: [[0, -92]],
  },
  bob: 5, // ふわふわの上下幅(px)
  tierNames: ["やさしい", "ふつう", "むずかしい"],
  tierMark: ["★", "★★", "★★★"],
  // 飛ぶ10: 杖の先から相手の胴へ山なりに
  fly: { fromDx: 71, fromY: 190, toY: 275, arc: 60, scale: 1.25, trail: 6 },
  // 数字の文字数に応じた縮み(分数 "7/3" は小さく)
  textScale: [1, 1, 1, 0.72, 0.56],
  pip: { gap: 10, gapNeon: 8, x: 40, y: 62 },
  labelY: 38, labelSize: 24, infoSize: 20, // 名前・「n問目 · 難しさ」の文字(スマホ幅に縮んでも読める大きさ)

  themes: {
    paper: {
      label: "絵本調", me: "#e8734a", foe: "#3f8f8b", ink: "#5a3a1a", accent: "#e8493a", text: "#5a3a1a",
      you: "あなた", foe_: "あいて", font: "ui-rounded, 'Hiragino Maru Gothic ProN', 'Hiragino Sans', system-ui, sans-serif",
      wiz: {
        me: { robe: "#e8734a", hat: "#d9573a", trim: "#fbe3a1", skin: "#fde0c8", beard: "#ffffff", staff: "#8b5a2b", orb: "#fbe3a1", eye: "#4a2a1a" },
        foe: { robe: "#3f8f8b", hat: "#2e6f78", trim: "#fbe3a1", skin: "#fde0c8", beard: "#f4f4f4", staff: "#8b5a2b", orb: "#fbe3a1", eye: "#4a2a1a" },
      },
    },
    night: {
      label: "夜", me: "#ffd35a", foe: "#8be8dc", ink: "#ffe28a", accent: "#fff2b0", text: "#e8e6ff",
      you: "あなた", foe_: "相手", font: "ui-serif, 'Hiragino Mincho ProN', Georgia, serif",
      wiz: {
        me: { robe: "#2b3a8c", hat: "#3b2a8f", trim: "#e8c96a", skin: "#f2d2b4", beard: "#e9e9f2", staff: "#a8793a", orb: "#ffe28a", eye: "#222222", stroke: "#141a4a", sw: 2 },
        foe: { robe: "#7a2a6c", hat: "#5a1f6a", trim: "#7fe0d4", skin: "#e9c4a6", beard: "#cfcfdc", staff: "#8a6a3a", orb: "#9ff0e6", eye: "#222222", stroke: "#2a0f3a", sw: 2 },
      },
    },
    ink: {
      label: "墨絵", me: "#1d1b1a", foe: "#5a5550", ink: "#1d1b1a", accent: "#c8352b", text: "#1d1b1a",
      you: "己", foe_: "敵", font: "'Hiragino Mincho ProN', 'Yu Mincho', ui-serif, serif",
      wiz: {
        me: { robe: "#1d1b1a", hat: "#1d1b1a", trim: "#c8352b", skin: "#f6efe0", beard: "#f6efe0", staff: "#3a2c20", orb: "#c8352b", eye: "#1d1b1a", stroke: "#1d1b1a", sw: 1.5 },
        foe: { robe: "#5a5550", hat: "#5a5550", trim: "#c8352b", skin: "#f6efe0", beard: "#f6efe0", staff: "#5a4a3a", orb: "#c8352b", eye: "#1d1b1a", stroke: "#3a3632", sw: 1.5 },
      },
    },
    neon: {
      label: "ネオン", me: "#ff5fb0", foe: "#4de8ff", ink: "#ff5fb0", accent: "#ffffff", text: "#aaaaaa",
      you: "YOU", foe_: "FOE", font: "ui-monospace, 'SF Mono', Menlo, monospace",
      wiz: {
        me: { robe: "#ff5fb0", hat: "#ff5fb0", trim: "#ff5fb0", skin: "#ff5fb0", beard: "#ff5fb0", staff: "#ff5fb0", orb: "#ff5fb0", eye: "#ff5fb0", stroke: "#ff5fb0", sw: 2.5, noFill: true },
        foe: { robe: "#4de8ff", hat: "#4de8ff", trim: "#4de8ff", skin: "#4de8ff", beard: "#4de8ff", staff: "#4de8ff", orb: "#4de8ff", eye: "#4de8ff", stroke: "#4de8ff", sw: 2.5, noFill: true },
      },
    },
  },
};

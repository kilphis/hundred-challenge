// 画面側の調整値。数値・色・文言・演出の長さはここだけに書く(仕組みのコードに数字を書かない)。

export const D = {
  // 名前札の色(person.color の番号 % 長さ)。明るい地に白い文字が読める中間の明度
  palette: [
    "#ef5350", "#ff8a3d", "#f2b01e", "#8bc34a", "#2eb872", "#1fb5ad", "#29a3e8", "#4f7cf0",
    "#7e68e8", "#b45fe0", "#e45fb0", "#ff6f91", "#a1887f", "#6d8b9a", "#c0a000", "#43a047",
  ],

  // 表の座標(layout.js)。pitch = 葉の間隔(横断方向)、gap = 列の間隔(進行方向)
  layout: {
    pitch: { ltr: 64, btt: 80 },
    gap: { ltr: 124, btt: 98 },
    pad: 46,
    card: { w: 76, h: 58 }, // 札1枚が占める四角(重なり検査にも使う)
  },

  card: { r: 20, nameShowZoom: 0.8, nameMaxFull: 5, nameMaxLong: 7 },

  camera: {
    maxZoom: 2.6,
    focusZoom: 1.25, // 自分の次の試合へ寄るときの拡大(全体表示より小さければ全体)
    easeMs: 520,
    fitPad: 10,
  },

  // 全試合ギャラリー。タイルの中身は design の大きさで組んで、列の幅に合わせて縮小する。cols = [[この幅(px)まで, 列数], …]
  gallery: { design: { w: 360, h: 460 }, gap: 10, cols: [[520, 2], [900, 3], [Infinity, 4]] },

  // 演出キュー。holdMs = その場面の最短の間(次の cue はこの間待つ)
  cue: {
    graceMs: 90, // state が先に来たとき、同じ瞬間の cue を待つ時間
    staleMs: 10000, // これより古い cue は再生しない(サーバー時刻の at との差)
    maxQueue: 14, // これを超えたら古い cue から捨てる(表は state で必ず正しくなる)
    timeoutMs: 12000, // 1場面がこれを超えたら打ち切る
    hold: { draw: 600, roundStart: 1500, matchStart: 800, reveal: 700, matchEnd: 1500, advance: 1200, bye: 800, champion: 4600, away: 200, back: 200, forfeit: 200 },
    fall: { staggerMs: 150, durMs: 560, fromY: 260 }, // 抽選: 札が落ちてくる
    fly: { durMs: 820, arc: 54 }, // 勝ち上がり: 札が次の枠へ飛ぶ
    shake: { durMs: 700 },
    fastRate: 0.25, // スキップ・動きを減らす設定のときの時間の倍率
    confetti: { n: 46, durMs: 1700, win: 22 },
  },

  rps: {
    moveMs: 12000, // 制限時間のバーの全長(サーバーから総時間が来ればそちら)
    warnMs: 3000,
    hands: { rock: "✊", scissors: "✌️", paper: "🖐️" },
    handNames: { rock: "グー", scissors: "チョキ", paper: "パー" },
    revealMs: 900,
  },

  // ロビーの「選べる設定」(settings.options の key → 見出し)
  optNames: { deck: "単語帳", form: "出題形式" },

  // 単語クイズ。規則の値(need・totalMs)は view から読む。ここは表示と偽サーバー(mock)だけ
  wordquiz: {
    moveMs: 12000, // バーの全長の既定(view の totalMs が優先)
    defMoveSec: 20, // 定義→英の制限(表示だけ。サーバーの wq_move_def_ms と同じ)
    warnMs: 4000, // 残りがこれ未満でバーが赤くなり、1秒ごとに warn 音
    optTimeoutMs: 2500, // 押したのにサーバーから答えが来ないとき、手元の「押した」表示を戻すまで
    tapBuzzMs: 15,
    // 問題の最初に出題形式を告げる帯の文言(長さは view の startAt が決める=サーバーの wq_intro_ms)。つづり打ちが入ったら spell を使う
    intro: { en2ja: "意味を選べ!", ja2en: "英単語を選べ!", def2en: "定義から単語を答えよ!", spell: "つづりを答えよ!" },
    // 待ち時間の単語学習(idle)。cards はサーバーが返す(1回 defs の study_cards 枚)。ttlMs を過ぎた先読みのカードは捨てて取り直す
    study: { ttlMs: 30000, title: "ひまつぶしに単語", flip: "タップで意味", back: "タップで語だけ", next: "次へ", loading: "カードを読み込み中…", empty: "カードがありません" },
    forms: { en2ja: "英語 → 日本語", ja2en: "日本語 → 英語", def2en: "英語の説明 → 英語" },
    text: {
      you: "あなた", matchPoint: "あと1点!", foul: "お手つき!", thinking: "考え中…", foulWait: "お手つき! 相手の答えを待っています",
      voidN: (n) => `点なし ×${n}`, bothFoul: "どちらもお手つき(点なし)", timeout: "時間切れ(点なし)",
      won: (sec) => `先に正解! ${sec}秒`, missed: (name, sec) => `${name} が先に正解 ${sec}秒 … あー、先に取られた`, first: (name, sec) => `${name} が先に正解! ${sec}秒`,
    },
    mock: { introMs: 1600, moveMs: 12000, moveDefMs: 20000, botDefMinMs: 4000, botDefMaxMs: 14000, need: 3, voidCap: 3, revealHold: 2000, botMinMs: 2500, botMaxMs: 9000, botAccPct: 70, studyCards: 5, deckLabel: "練習帳(12語)",
      formChoices: [{ id: "mix", label: "混ぜる" }, { id: "en2ja", label: "英→和" }, { id: "ja2en", label: "和→英" }, { id: "def2en", label: "定義→英" }] }, // サーバーと同じ値(偽サーバー用)
  },

  // メイクテン。規則の値は src/defs.gleam の m10_* と同じ(サーバーと同じ)。mock と表示の値は画面側だけ
  make10: {
    target: 10, low: 1, high: 9, count: 4, retry: 100, fallback: [1, 2, 3, 4], // サーバーと同じ
    moveMs: 45000, need: 2, // need = HP(2先取)。 // サーバーと同じ(バーの全長は view の totalMs が優先)
    ops: [["+", "+"], ["-", "−"], ["*", "×"], ["/", "÷"]], // [記号(通信), 表示]。− は U+2212
    warnMs: 8000, // 残りがこれ未満でバーが赤くなり、1秒ごとに warn 音
    passConfirmMs: 3000, // 「あきらめる」の確認の有効時間
    badMs: 1400, // 「その組み合わせは計算できません」を出す長さ
    mock: { botMinMs: 5000, botMaxMs: 14000, revealHold: 3500, timeoutCap: 2, openMs: 0 }, // 偽サーバー用(ボットは3段階で合体する)
    text: { zero: "その組み合わせは計算できません", pending: "10! 判定中…", missed: "あー、先に取られた", wrong: (s) => `最後は ${s} でした`, timeout: "時間切れ!", passed: "あきらめた", thinking: "考え中…" },
  },

  net: {
    hbMs: 5000,
    retryMs: [500, 1000, 2000, 5000],
    awayWarnMs: 15000,
  },

  sfx: { master: 0.5 },

  names: { final: ["決勝", "準決勝", "準々決勝"], nth: (r) => `${r + 1}回戦` },

  text: {
    appName: "勝ちのぼり",
    tagline: "友だちと勝ち上がる、ひとやすみトーナメント",
    reconnecting: "再接続中…",
    wait: "ホストを待っています",
    bye: "不戦",
    drawN: (n) => `あいこ ×${n}`,
    yourNext: (name, round) => `次は ${round}: ${name} と対戦`,
    spectating: (n) => `観戦 ${n}人`,
    watching: "👁 観戦中",
    paused: (name, sec) => `${name} さんの接続を待っています${sec != null ? `(あと ${sec} 秒)` : ""}`,
    champion: "優勝",
    idle: { title: "ひまなときに", close: "とじる" },
    gallery: { btn: "⊞ 全試合", single: "1試合ずつ", loud: "音が出ています", soundHere: "この試合の音を出す", empty: "進行中の試合がありません" },
    idle: { title: "ひまなときに", close: "とじる" },
    // 参加者 ⇄ 観戦者(ロビーだけ。抽選のあとは変えられない)
    roles: {
      pick: "どちらで入る?", player: "参加する", spectator: "観戦する",
      playersTitle: "参加者", spectatorsTitle: "観戦者",
      toPlayer: "参加者になる", toSpectator: "観戦者になる",
      full: (n) => `参加者がいっぱいです(${n}人まで)`,
      noSpectators: "観戦者はまだいません",
      lateNote: "抽選のあとに入ったので、観戦者として見られます",
    },
  },
  // ホストの診断(web/diag.js)。接続待ちの原因を、サーバーが見た事実から言い当てる
  diag: {
    state: { watching: "見ている", hidden: "画面が裏", away: "切断中", unknown: "未確認" },
    out: "抽選から外れます",
    ago: (s) => (s < 90 ? `${s}秒` : `${Math.round(s / 60)}分`),
    // 切断中の原因(上から当てはまった最初のもの)
    cause: {
      closedHidden: "画面が裏に回ったまま切れた(スマホのロック・別アプリ・別タブ)",
      closedOffline: "端末が「回線なし」と報告したあとに切れた(Wi-Fi・電波)",
      closedSilent: "画面から何も届かないまま切れた(ページを閉じた・読み込み中)",
      closedVisible: "画面は表だったのに切れた(回線の瞬断・ルーター・サーバー側)",
      openHidden: "つながりは開いたまま、画面が裏で信号が止まっている(ブラウザの節電・スリープ直前)",
      openStuck: "つながりは開いたまま信号だけ止まった(端末のスリープ・固まり・回線詰まり)",
    },
    hiddenNow: (sec) => `画面が裏(${sec}秒前から)。戻れば続く`,
    drop: { 1006: "異常切断(回線が落ちた)", 1001: "ページを離れた・閉じた", 1000: "正常に閉じた", other: (c) => `コード ${c}` },
    lastDrop: (ago, reason, ms, hidden, on) => `直前の切断 ${ago}前: ${reason} · ${Math.round(ms / 1000)}秒つながらず${hidden ? " · 画面は裏" : ""}${on ? "" : " · 回線なし"}`,
    rebinds: (n) => `つなぎ直し ${n}回`,
  },
};

export function roundName(round, rounds) {
  const fromEnd = rounds - 1 - round;
  return D.names.final[fromEnd] ?? D.names.nth(round);
}

export function colorOf(person) {
  const c = person && Number.isFinite(person.color) ? person.color : 0;
  return D.palette[((c % D.palette.length) + D.palette.length) % D.palette.length];
}

export function initialOf(name) {
  const s = Array.from(String(name ?? "?").trim());
  return s.length ? s[0] : "?";
}

export const NAME_MAX = 8;

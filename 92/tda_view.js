// tda.json(tda/analyze.py の出力)をバーコードにして描く。
const W = 860, ROW = 7, PAD = { l: 44, r: 16, t: 14, b: 26 };

function barcode(bars, xmax, color, maxRows) {
  const rows = bars.slice(0, maxRows);
  const h = PAD.t + rows.length * ROW + PAD.b;
  const x = (v) => PAD.l + (v / xmax) * (W - PAD.l - PAD.r);
  let s = `<svg viewBox="0 0 ${W} ${h}" role="img">`;
  for (let t = 0; t <= xmax + 1e-9; t += 0.5) {
    s += `<line x1="${x(t)}" x2="${x(t)}" y1="${PAD.t}" y2="${h - PAD.b}" stroke="#eee"/>`;
    s += `<text x="${x(t)}" y="${h - 8}" font-size="11" fill="#999" text-anchor="middle">${t}</text>`;
  }
  rows.forEach(([b, d], i) => {
    const y = PAD.t + i * ROW;
    s += `<line x1="${x(b)}" x2="${x(Math.max(d, b + 0.012))}" y1="${y + 3}" y2="${y + 3}" stroke="${color}" stroke-width="4" stroke-linecap="round"/>`;
  });
  return s + "</svg>";
}

export async function renderTda(el) {
  let j;
  try { j = await (await fetch("tda.json")).json(); }
  catch { el.innerHTML = "<p class='note'>tda.json がありません。<code>uv run tda/analyze.py</code> で作ります。</p>"; return; }

  const xmax = 3.5;
  const h1max = j.h1.length ? Math.max(...j.h1.map(([b, d]) => d - b)) : 0;
  const h0 = j.h0.map(([b, d]) => [b, d]).sort((a, c) => c[1] - a[1]);
  el.innerHTML = `
    <p>貸出 1 回を 1 点とみなし、2 点の距離を<b>「貸出日の離れ具合」と「分類の遠さ」</b>から作ります。
    ${j.days_unit} 日ぶん離れると、分類が 1 段(例: 数学の中の別の細目)違うのと同じ遠さ。
    距離の目盛りを上げながら点をつなぎ、<b>つながり(H0)</b>と<b>輪(H1)</b>がいつ生まれ、いつ消えるかを棒で表したのが下の図です。</p>
    <p class="bc-title">H0 — つながり(長い棒 ＝ 長いあいだ別々だった読書のかたまり) <span class="note">上位 40 本 / 全 ${j.h0.length + j.h0_infinite} 本</span></p>
    ${barcode(h0, xmax, "#5b87c5", 40)}
    <p class="bc-title">H1 — 輪(分野を巡って元に戻る読み方) <span class="note">全 ${j.h1.length} 本</span></p>
    ${barcode(j.h1, xmax, "#c0583a", 48)}
    <p><b>読み取り:</b> 輪の棒は、いちばん長いものでも ${h1max.toFixed(2)} で、目盛り全体(約 3)に比べてごく短いです。
    「分野を巡って元に戻ってくる」と言えるような<b>はっきりした輪は、この距離の作り方では見つかりません</b>。
    短い棒の多くはノイズの範囲で、輪がある根拠にはなりません。
    ただし「輪が無い」ことは「読書が一直線」を意味しません。距離のつくり方を変えれば別の形が見えるかもしれません。
    H0 の棒が 3.0 で一斉に消えるのは、分類の遠さが 0〜3 の整数で、同じ時期に借りた別の「類」の本どうしの距離がちょうど 3 になるためです。</p>
    <p class="note">距離のつくり方は <code>tda/analyze.py</code> の先頭に書いてあります。日数の重み(${j.days_unit} 日)を変えると形が変わります。</p>`;
}

// charmaker.js — キャラクター C をその場で作る。
// 色・髪型・袖・脚・スカートを変えると、C の a・b と踊りがすぐ描き直される(描くのは同じ5つの関数)。
// 作った C はこのブラウザに自動で残る。下の「defs.js に貼る形」を defs.js の CHARS に足せば、上の表にも並ぶ。
(() => {
  const KEY = 'day44-charC';
  const clone = o => JSON.parse(JSON.stringify(o));
  const presetHair = (hair, bangs) => clone({ ...HAIR_PRESETS[hair], bangs: BANGS_PRESETS[bangs] });
  const fresh = from => Object.assign(clone(CHARS[from]), { name: 'C: 新しい子' },
    { hairP: CHARS[from].hairP ? clone(CHARS[from].hairP) : presetHair(CHARS[from].hair, CHARS[from].bangs) });
  let C = null;
  try { C = JSON.parse(localStorage.getItem(KEY)); } catch { /* 保存なし */ }
  if (!C || !C.pal || !C.skirt) C = fresh('A');
  if (!C.hairP) C.hairP = presetHair(C.hair || 'long', C.bangs || 'side');   // 前の形式から移す
  const store = () => { try { localStorage.setItem(KEY, JSON.stringify(C)); } catch { /* 無視 */ } };

  const hex = c => '#' + c.toString(16).padStart(6, '0');
  const unhex = s => parseInt(s.slice(1), 16);
  const lighten = (c, f) => [16, 8, 0].reduce((acc, sh) => {
    const v = (c >> sh) & 255; return acc | (Math.round(v + (255 - v) * f) << sh);
  }, 0);
  // 1色から決まる色は自動で作る(袖 = 上着、スカートの帯 = スカートを暗く、髪のつや = 髪を明るく)
  function derive() {
    C.pal.sleeve = C.pal.top;
    C.pal.band = scale(C.pal.skirt, 0.65);
    C.pal.hairHi = lighten(C.pal.hair, 0.35);
  }

  const COLORS = [['skin', '肌'], ['hair', '髪'], ['eye', '目'], ['top', '上着'], ['collar', '襟・袖口'],
                  ['ribbon', 'リボン・ボタン'], ['skirt', 'スカート'], ['legs', '靴下・タイツ'], ['shoes', '靴']];
  const CHOICES = [
    ['sleeves', '袖', [['short', '半袖'], ['long', '長袖']]],
    ['legwear', '脚', [['socks', 'ハイソックス'], ['tights', 'タイツ']]],
  ];
  // 髪の数字 [パーツ, 名前, 表示, 最小, 最大, 刻み](sprite.js の drawHair の説明と同じ)
  const HAIR = [
    ['back', 'len', '後ろ髪の長さ', 0, 24, 1], ['back', 'width', '後ろ髪の幅', 6, 9, 0.1],
    ['back', 'spread', '裾の広がり', -1, 3, 0.1], ['back', 'tips', '毛先の間隔(0=なし)', 0, 5, 1],
    ['tail', 'count', '尻尾の数', 0, 2, 1], ['tail', 'side', '1本のとき 左/右', -1, 1, 2],
    ['tail', 'rootY', '尻尾の根元', -8, 2, 0.5], ['tail', 'len', '尻尾の長さ', 4, 24, 1],
    ['tail', 'thick', '尻尾の太さ', 1, 3.5, 0.1],
    ['bangs', 'base', '前髪の高さ', -6, 1, 1], ['bangs', 'slope', '前髪の傾き', -1, 1, 0.05],
    ['bangs', 'jag', 'ぎざぎざの段', 0, 2, 1], ['bangs', 'period', 'ぎざぎざの間隔', 1, 5, 1],
    ['side', 'len', '横髪の長さ', 0, 14, 1], ['side', 'thick', '横髪の太さ', 0.8, 3, 0.1],
  ];
  const SKIRT = [['len', '丈', 5, 13, 1], ['flare', '広がり', 0, 12, 0.5], ['folds', 'ひだ・波の数', 2, 10, 1]];

  const root = document.getElementById('maker');
  root.innerHTML = `
    <div class="maker">
      <div class="maker-view">
        <div class="prevs">
          ${['a', 'b', 'dance'].map(k => `<div><canvas id="c-${k}" width="48" height="48"></canvas>
            ${k === 'dance' ? '踊り(上と同じコマ)' : POSES[k].name}</div>`).join('')}
        </div>
        <div class="codebox">
          <h2 style="margin-top:12px">defs.js に貼る形(CHARS の中に足す)</h2>
          <pre id="c-code"></pre>
          <button id="c-copy">コピー</button> <span id="c-msg" class="sub" style="font-size:12px"></span>
        </div>
      </div>
      <div class="maker-ctl">
        <div class="grp">
          <div class="ctl">名前<input id="c-name" class="span2"></div>
          <div style="margin:4px 0 0">始めから: <button data-from="A">A を写す</button> <button data-from="B">B を写す</button></div>
        </div>
        <div class="grp">
          <h2>色</h2>
          <div class="colors">
            ${COLORS.map(([k, l]) => `<label><input type="color" data-color="${k}"> ${l}</label>`).join('')}
          </div>
        </div>
        <div class="grp">
          <h2>髪</h2>
          <div style="margin-bottom:6px">元にする: <button data-hair="long">ロング</button> <button data-hair="bob">ボブ+尻尾</button>
            / 前髪 <button data-bangs="side">流す</button> <button data-bangs="straight">ぱっつん</button></div>
          ${HAIR.map(([g, k, l, lo, hi, st]) => `<div class="ctl">${l}
            <input type="range" data-hp="${g}.${k}" min="${lo}" max="${hi}" step="${st}"><span data-hpv="${g}.${k}"></span></div>`).join('')}
        </div>
        <div class="grp">
          <h2>形</h2>
          ${CHOICES.map(([k, l, opts]) => `<div class="ctl">${l}<select data-choice="${k}" class="span2">
            ${opts.map(([v, t]) => `<option value="${v}">${t}</option>`).join('')}</select></div>`).join('')}
          <label><input type="checkbox" data-flag="ribbon"> 胸のリボン(外すと丸襟)</label>
          <label><input type="checkbox" data-flag="buttons"> ボタン</label>
        </div>
        <div class="grp">
          <h2>スカート</h2>
          <div class="ctl">形<select data-skirt-style class="span2">
            <option value="pleat">プリーツ</option><option value="flare">フレア</option></select></div>
          ${SKIRT.map(([k, l, lo, hi, st]) => `<div class="ctl">${l}
            <input type="range" data-skirt="${k}" min="${lo}" max="${hi}" step="${st}"><span data-skirt-v="${k}"></span></div>`).join('')}
          <label><input type="checkbox" data-skirt-hem> 裾に帯</label>
        </div>
      </div>
    </div>`;
  const $ = s => root.querySelector(s);

  function fillControls() {
    $('#c-name').value = C.name;
    for (const [k] of COLORS) $(`[data-color="${k}"]`).value = hex(C.pal[k]);
    for (const [k] of CHOICES) $(`[data-choice="${k}"]`).value = C[k];
    for (const [g, k] of HAIR) {
      $(`[data-hp="${g}.${k}"]`).value = C.hairP[g][k]; $(`[data-hpv="${g}.${k}"]`).textContent = C.hairP[g][k];
    }
    for (const k of ['ribbon', 'buttons']) $(`[data-flag="${k}"]`).checked = !!C[k];
    $('[data-skirt-style]').value = C.skirt.style;
    for (const [k] of SKIRT) { $(`[data-skirt="${k}"]`).value = C.skirt[k]; $(`[data-skirt-v="${k}"]`).textContent = C.skirt[k]; }
    $('[data-skirt-hem]').checked = !!C.skirt.hemBand;
  }

  function read(e) {
    const t = e.target, d = t.dataset;
    if (t.id === 'c-name') C.name = t.value;
    else if (d.color) C.pal[d.color] = unhex(t.value);
    else if (d.choice) C[d.choice] = t.value;
    else if (d.hp) {
      const [g, k] = d.hp.split('.'); C.hairP[g][k] = +t.value; $(`[data-hpv="${d.hp}"]`).textContent = t.value;
    }
    else if (d.flag) C[d.flag] = t.checked;
    else if ('skirtStyle' in d) C.skirt.style = t.value;
    else if (d.skirt) { C.skirt[d.skirt] = +t.value; $(`[data-skirt-v="${d.skirt}"]`).textContent = t.value; }
    else if ('skirtHem' in d) C.skirt.hemBand = t.checked;
    else return;
    update();
  }
  root.addEventListener('input', read);
  root.addEventListener('change', read);
  root.addEventListener('click', e => {
    const d = e.target.dataset;
    if (d.from) C = fresh(d.from);
    else if (d.hair) Object.assign(C.hairP, clone(HAIR_PRESETS[d.hair]));
    else if (d.bangs) C.hairP.bangs = clone(BANGS_PRESETS[d.bangs]);
    else return;
    fillControls(); update();
  });

  // ---- 描く ----
  let lastFrame = -1;
  const paintC = (id, pose) =>
    document.getElementById(id).getContext('2d').putImageData(new ImageData(makeSprite(C, pose, options()), 48, 48), 0, 0);
  function update() {
    derive(); store();
    paintC('c-a', POSES.a); paintC('c-b', POSES.b); paintC('c-dance', dancePose(frame, false));
    lastFrame = frame;
    $('#c-code').textContent = code();
  }
  (function loop() {                                  // 上の踊りと同じコマに合わせる
    if (frame !== lastFrame) { lastFrame = frame; paintC('c-dance', dancePose(frame, false)); }
    requestAnimationFrame(loop);
  })();
  document.querySelectorAll('#funcs input, #shade, #outline, input[name=view]').forEach(e =>
    e.addEventListener('change', update));

  // ---- defs.js に貼る形 ----
  function code() {
    const v = x => typeof x === 'string' ? `'${x}'` : x;
    const pal = Object.entries(C.pal).map(([k, c]) => `${k}: 0x${c.toString(16).padStart(6, '0')}`);
    const lines = [];
    for (let i = 0; i < pal.length; i += 5) lines.push('      ' + pal.slice(i, i + 5).join(', ') + ',');
    return `  C: {
    name: ${v(C.name)},
    pal: {
${lines.join('\n')}
    },
    sleeves: ${v(C.sleeves)}, legwear: ${v(C.legwear)},
    hairP: {
${['back', 'tail', 'bangs', 'side'].map(g => `      ${g}: { ${Object.entries(C.hairP[g]).map(([k, x]) => `${k}: ${x}`).join(', ')} },`).join('\n')}
    },
    ribbon: ${C.ribbon}, buttons: ${C.buttons},
    skirt: { len: ${C.skirt.len}, flare: ${C.skirt.flare}, style: ${v(C.skirt.style)}, folds: ${C.skirt.folds}, hemBand: ${C.skirt.hemBand} },
  },`;
  }
  $('#c-copy').addEventListener('click', async () => {
    const msg = $('#c-msg');
    try { await navigator.clipboard.writeText(code()); msg.textContent = 'コピーしました'; }
    catch {
      const r = document.createRange(); r.selectNodeContents($('#c-code'));
      getSelection().removeAllRanges(); getSelection().addRange(r);
      msg.textContent = '選択したので ⌘C でコピーしてください';
    }
  });

  fillControls(); update();
})();

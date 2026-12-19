/* 文字の戸棚。1字ごとに1つの仕切りがあり、同じ字の切れ端が何枚か山になっている。
   山のいちばん上をつまんで台紙へドラッグすると、1枚ずつ引き出せる(引くたびに次の版が上に来る)。
   指は長押し(約250ms)でつまむ(それより前に動かすとスクロール)。
   字が多い(漢字は約2千)ので、仕切りの中身は画面に見えているものだけ作る(IntersectionObserver)。 */
const Cabinet = (() => {
  const HIRA = 'あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをんがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽっゃゅょぁぃぅぇぉ';
  const KANA = [...HIRA].map(c => String.fromCharCode(c.charCodeAt(0) + 0x60)).join('') + 'ー';
  const KIGO = '！？、。…「」・〜ー０１２３４５６７８９★○×♥';
  const SORTS = { 'よく使う順': KANJI_DEFS.FREQ, '部首順': KANJI_DEFS.BUSHU };   // 部首順 = コード順(康熙部首→画数)
  const TEXT = { ひら: HIRA, カナ: KANA, 記号: KIGO };
  const TABS = ['漢字', 'ひら', 'カナ', '記号', '手書き'];
  const lsGet = k => { try { return localStorage.getItem(k); } catch (e) { return null; } };
  const lsSet = (k, v) => { try { localStorage.setItem(k, v); } catch (e) {} };
  let tab = '漢字', query = '', sort = SORTS[lsGet('chosenjo.sort')] ? lsGet('chosenjo.sort') : 'よく使う順';
  const grid = document.getElementById('cells'), wrap = document.getElementById('cellwrap'), tabs = document.getElementById('tabs'), q = document.getElementById('search');
  const bar = document.createElement('div'); bar.id = 'cabbar'; wrap.parentNode.insertBefore(bar, wrap);
  const open = new Set();                  // 展開中の字
  const FAN = 12;                          // 展開で見せる枚数(山の上から)

  function pile(ch) {                      // 山: 引くと出てくる版を上に、あと2枚を下に重ねる
    const div = document.createElement('div'); div.className = 'pile';
    const st = Editor.cut(), v0 = Editor.pullCount(ch);
    for (let j = 2; j >= 0; j--) {
      const { pc, lk } = P.el(st, ch, v0 + j);
      pc.style.cssText = `position:absolute;left:${50 - j * 5}%;top:${50 + j * 4}%;font-size:${40}cqw;transform:translate(-50%,-50%) rotate(${lk.rot + j * 6}deg)`;
      div.appendChild(pc);
    }
    return div;
  }
  function fan(ch) {                       // 展開: 山の上から FAN 枚を並べ、好きな1枚をつまんで引き出せる
    const div = document.createElement('div'); div.className = 'fan';
    const st = Editor.cut(), v0 = Editor.pullCount(ch);
    const lab = document.createElement('span'); lab.className = 'fan-ch'; lab.textContent = ch; div.appendChild(lab);
    const x = document.createElement('button'); x.className = 'fan-close'; x.textContent = '▴ たたむ'; x.title = '山にたたむ';
    x.addEventListener('pointerdown', e => e.stopPropagation());
    x.addEventListener('click', e => { e.stopPropagation(); open.delete(ch); redo(ch); });
    div.appendChild(x);
    for (let j = 0; j < FAN; j++) {
      const t = document.createElement('div'); t.className = 'tile'; t.title = `${j + 1}枚目を引き出す`;
      const { pc, lk } = P.el(st, ch, v0 + j);
      pc.style.cssText = `position:absolute;left:50%;top:50%;font-size:40cqw;transform:translate(-50%,-50%) rotate(${lk.rot}deg)`;
      t.appendChild(pc);
      Gesture.press(t, e => Editor.pull(ch, e, () => redo(ch), v0 + j));
      div.appendChild(t);
    }
    return div;
  }
  function redo(ch) { document.querySelectorAll('.cell').forEach(c => { if (c.dataset.ch === ch && !c.classList.contains('hand')) { const n = cell(ch); c.replaceWith(n); if (c._on) fill(n); io.observe(n); } }); }   // 見えていた仕切りは、その場で中身まで作る(後回しだと、置いた瞬間に一瞬空になる)

  /* 仕切り。中身(山/展開)は fill で作り、見えなくなったら empty で捨てる */
  const fill = c => {
    if (c._on) return; c._on = true;
    c.appendChild(open.has(c.dataset.ch) && !c.classList.contains('hand') ? fan(c.dataset.ch) : c.classList.contains('hand') ? handPile(c) : pile(c.dataset.ch));
  };
  const empty = c => { if (!c._on || c.classList.contains('open')) return; c._on = false; c.querySelectorAll('.pile,.fan,img.hi').forEach(n => n.remove()); };
  const io = new IntersectionObserver(es => es.forEach(e => e.isIntersecting ? fill(e.target) : empty(e.target)), { rootMargin: '300px' });

  function cell(ch) {
    const isOpen = open.has(ch);
    const c = document.createElement('div'); c.className = 'cell' + (isOpen ? ' open' : ''); c.dataset.ch = ch;
    c.title = isOpen ? '' : ch + '：クリックで展開、ドラッグで1枚引き出す';
    c.innerHTML = `<b class="lab">${ch}</b>`;
    const tg = document.createElement('button'); tg.className = 'tg'; tg.textContent = isOpen ? '▴' : '▾';
    tg.title = isOpen ? '山にたたむ' : '山を展開して全部見る';
    tg.addEventListener('pointerdown', e => e.stopPropagation());
    tg.addEventListener('click', e => { e.stopPropagation(); isOpen ? open.delete(ch) : open.add(ch); redo(ch); });
    c.appendChild(tg);
    if (!isOpen) Gesture.press(c, e => Editor.pull(ch, e, () => redo(ch)), () => { open.add(ch); redo(ch); });   // クリック=山を展開、ドラッグ=1枚引き出す
    return c;
  }

  /* 手書きの仕切り(画像1枚=1つの切れ端。引いても減らない) */
  function handPile(c) {
    const im = document.createElement('img'); im.className = 'hi'; im.src = P.imgs[c.dataset.id] || ''; im.draggable = false; return im;
  }
  function handCell(it) {
    const c = document.createElement('div'); c.className = 'cell hand'; c.dataset.ch = it.ch; c.dataset.id = it.id;
    c.title = '台紙へ引き出す'; c.innerHTML = `<b class="lab">${it.ch || ''}</b>`;
    const x = document.createElement('button'); x.className = 'tg'; x.textContent = '×'; x.title = '戸棚から捨てる(貼ったものは残る)';
    x.addEventListener('pointerdown', e => e.stopPropagation());
    x.addEventListener('click', e => { e.stopPropagation(); Hand.remove(it.id); render(); });
    c.appendChild(x);
    Gesture.press(c, e => Editor.pull(it.ch, e, null, it.id, 'H'));
    return c;
  }

  function buildBar() {
    bar.innerHTML = '';
    if (query) return;
    if (tab === '漢字') {
      const l = document.createElement('span'); l.className = 'lbl'; l.textContent = '並び:'; bar.appendChild(l);
      Object.keys(SORTS).forEach(s => {
        const b = document.createElement('button'); b.textContent = s; b.classList.toggle('on', s === sort);
        b.onclick = () => { sort = s; lsSet('chosenjo.sort', s); grid.parentNode.scrollTop = 0; render(); }; bar.appendChild(b);
      });
    } else if (tab === '手書き') {
      const b = document.createElement('button'); b.textContent = '＋ 写真から切り抜く'; b.onclick = () => Hand.open(); bar.appendChild(b);
      const l = document.createElement('span'); l.className = 'lbl'; l.textContent = `${Hand.list().length} 枚`; bar.appendChild(l);
    }
  }
  function render(keepScroll = true) {
    const st = wrap.scrollTop;
    tabs.querySelectorAll('button').forEach(b => b.classList.toggle('on', !query && b.dataset.tab === tab));
    buildBar(); io.disconnect(); grid.innerHTML = '';
    const frag = document.createDocumentFragment(), cells = [];
    if (query) {
      Hand.list().filter(it => it.ch && query.includes(it.ch)).forEach(it => cells.push(handCell(it)));
      [...new Set([...query].filter(c => c.trim()))].forEach(ch => cells.push(cell(ch)));
    } else if (tab === '手書き') Hand.list().forEach(it => cells.push(handCell(it)));
    else [...(tab === '漢字' ? SORTS[sort] : TEXT[tab])].forEach(ch => cells.push(cell(ch)));
    cells.forEach(c => frag.appendChild(c)); grid.appendChild(frag); cells.forEach(c => io.observe(c));
    if (keepScroll) wrap.scrollTop = st;
  }

  TABS.forEach(t => {
    const b = document.createElement('button'); b.textContent = t; b.dataset.tab = t;
    b.onclick = () => { tab = t; query = ''; q.value = ''; wrap.scrollTop = 0; render(false); }; tabs.appendChild(b);
  });
  q.addEventListener('input', () => { query = q.value; render(false); });
  return { render, sortMode: () => sort, setSort: s => { sort = s; render(false); }, setTab: t => { tab = t; query = ''; render(false); } };
})();
Cabinet.render();

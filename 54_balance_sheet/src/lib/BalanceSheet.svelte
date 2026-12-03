<script>
  // 金額に比例した高さの箱で描くBS。selectable のときは科目をクリックで選べる。
  // reveal = { flags: {id:説明}, neutral: {id:説明} } を渡すと答え合わせの色になる。
  let {
    company,
    highlight = [],
    selectable = false,
    selected = [],
    onToggle = () => {},
    reveal = null,
    compact = false,
  } = $props();

  const SEC_NAME = { ca: '流動資産', fa: '固定資産', cl: '流動負債', fl: '固定負債', eq: '純資産' };
  const sumOf = (items) => items.reduce((a, i) => a + i.v, 0);
  const fmt = (v) => v.toLocaleString('ja-JP');

  function sections(keys) {
    return keys
      .map((sec) => {
        const items = company.items.filter((i) => i.sec === sec);
        return { sec, name: SEC_NAME[sec], items, total: sumOf(items) };
      })
      .filter((s) => s.items.length);
  }

  let left = $derived(sections(['ca', 'fa']));
  let right = $derived(sections(['cl', 'fl', 'eq']));
  let total = $derived(sumOf(left.flatMap((s) => s.items)));
  let flowMax = $derived(Math.max(1, ...(company.flows ?? []).map((f) => Math.abs(f.v))));

  function cls(id) {
    const on = selected.includes(id);
    if (reveal) {
      if (reveal.flags[id]) return on ? 'hit' : 'missed';
      if (on) return 'wrong';
      return '';
    }
    return [highlight.includes(id) ? 'hl' : '', on ? 'sel' : ''].join(' ');
  }
  const click = (id) => selectable && onToggle(id);
</script>

<figure class="bs" class:compact>
  <figcaption>
    <strong>{company.name}</strong>
    <span class="unit">単位:{company.unit}</span>
  </figcaption>

  <div class="heads">
    <div>資産 <b>{fmt(total)}</b></div>
    <div>負債 + 純資産 <b>{fmt(total)}</b></div>
  </div>

  <div class="cols">
    {#each [left, right] as col}
      <div class="col">
        {#each col as s}
          <div class="sec sec-{s.sec}" style="flex: {Math.max(s.total, 0)} 1 0">
            <div class="tag"><span>{s.name}</span><small>{fmt(s.total)}</small></div>
            <div class="items">
              {#each s.items as it (it.id)}
                <button
                  class="item {cls(it.id)}"
                  class:neg={it.v < 0}
                  class:clickable={selectable}
                  style="flex: {Math.max(it.v, 0)} 1 0"
                  disabled={!selectable}
                  onclick={() => click(it.id)}
                >
                  <span class="lab">{it.label}</span>
                  <span class="val">{fmt(it.v)}</span>
                </button>
              {/each}
            </div>
          </div>
        {/each}
      </div>
    {/each}
  </div>

  {#if company.flows}
    <div class="flows">
      <div class="ftitle">1年のお金の動き</div>
      {#each company.flows as f (f.id)}
        <button
          class="flow {cls(f.id)}"
          class:clickable={selectable}
          disabled={!selectable}
          onclick={() => click(f.id)}
        >
          <span class="lab">{f.label}</span>
          <span class="bar"><i class:out={f.v < 0} style="width:{(Math.abs(f.v) / flowMax) * 100}%"></i></span>
          <span class="val">{f.v > 0 ? '+' : '−'}{fmt(Math.abs(f.v))}</span>
        </button>
      {/each}
    </div>
  {/if}
</figure>

<style>
  .bs { margin: 0; background: var(--paper); border: 1px solid var(--rule); border-radius: 10px; padding: 14px; box-shadow: 0 1px 0 var(--rule); }
  figcaption { display: flex; justify-content: space-between; align-items: baseline; gap: 8px; margin-bottom: 8px; }
  figcaption strong { font-family: var(--serif); font-size: 1.05rem; }
  .unit { font-size: 0.75rem; color: var(--muted); }
  .heads { display: grid; grid-template-columns: 1fr 1fr; gap: 6px; font-size: 0.78rem; color: var(--muted); margin-bottom: 4px; }
  .heads b { color: var(--ink); font-variant-numeric: tabular-nums; }
  .cols { display: grid; grid-template-columns: 1fr 1fr; gap: 6px; height: 440px; }
  .compact .cols { height: 340px; }
  .col { display: flex; flex-direction: column; gap: 3px; min-width: 0; }
  .sec { display: flex; gap: 3px; }
  .tag { writing-mode: vertical-rl; display: flex; align-items: center; justify-content: space-between; width: 20px; font-size: 0.68rem; letter-spacing: 0.1em; color: #fff; border-radius: 4px; padding: 4px 0; overflow: hidden; }
  .tag small { font-size: 0.6rem; opacity: 0.85; letter-spacing: 0; }
  .items { flex: 1; display: flex; flex-direction: column; gap: 2px; min-width: 0; }
  .sec-ca .tag, .sec-fa .tag { background: var(--asset); }
  .sec-cl .tag, .sec-fl .tag { background: var(--debt); }
  .sec-eq .tag { background: var(--eq); }
  .item {
    min-height: 26px; display: flex; justify-content: space-between; align-items: center; gap: 6px;
    padding: 2px 8px; border-radius: 4px; border: 1.5px solid transparent; font: inherit; font-size: 0.76rem;
    text-align: left; color: var(--ink); cursor: default; transition: box-shadow .2s, border-color .2s, background .2s; overflow: hidden;
  }
  .sec-ca .item, .sec-fa .item { background: var(--asset-bg); }
  .sec-cl .item, .sec-fl .item { background: var(--debt-bg); }
  .sec-eq .item { background: var(--eq-bg); }
  .item.neg { flex: 0 0 26px !important; background: var(--bad-bg) !important; }
  .lab { overflow: hidden; display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; line-height: 1.25; min-width: 0; }
  .val { font-variant-numeric: tabular-nums; font-weight: 700; flex-shrink: 0; }
  .neg .val { color: var(--bad); }
  .clickable { cursor: pointer; }
  .clickable:hover { border-color: var(--ink); }
  .hl { border-color: var(--accent); box-shadow: 0 0 0 3px var(--accent-glow); }
  .sel { border-color: var(--bad); box-shadow: inset 0 0 0 2px var(--bad); }
  .sel .lab::before { content: '?! '; color: var(--bad); font-weight: 900; }
  .hit { border-color: var(--bad); box-shadow: inset 0 0 0 2px var(--bad); }
  .hit .lab::before { content: '◎ '; color: var(--bad); font-weight: 900; }
  .missed { border: 2px dashed var(--bad); }
  .missed .lab::before { content: '見落とし '; color: var(--bad); font-weight: 900; font-size: 0.68rem; }
  .wrong { opacity: 0.55; text-decoration: line-through; }

  .flows { margin-top: 12px; border-top: 1px dashed var(--rule); padding-top: 8px; display: flex; flex-direction: column; gap: 3px; }
  .ftitle { font-size: 0.75rem; color: var(--muted); }
  .flow { display: grid; grid-template-columns: minmax(0, 11em) 1fr 4em; gap: 8px; align-items: center; font: inherit; font-size: 0.76rem; background: none; border: 1.5px solid transparent; border-radius: 4px; padding: 3px 6px; color: var(--ink); text-align: left; }
  .bar { height: 10px; background: var(--rule); border-radius: 5px; overflow: hidden; }
  .bar i { display: block; height: 100%; background: var(--eq); border-radius: 5px; }
  .bar i.out { background: var(--debt); }
  .flow .val { text-align: right; }

  @media (max-width: 520px) {
    .cols { height: 380px; }
    .item { font-size: 0.68rem; padding: 2px 5px; }
  }
</style>

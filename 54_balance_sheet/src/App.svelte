<script>
  import BalanceSheet from './lib/BalanceSheet.svelte';
  import Quiz from './lib/Quiz.svelte';
  import { COMPANIES, checkBalance } from './defs/companies.js';
  import { STAGES } from './defs/stages.js';
  import { FINAL, RANKS } from './defs/final.js';

  checkBalance();

  // screen: title → stage(段階クイズ) → pick(怪しい所を選ぶ) → reveal(答え合わせ) → finalq → result
  let screen = $state('title');
  let si = $state(0); // 段階の番号
  let qi = $state(0); // 段階の中の設問番号
  let fqi = $state(0); // 最終問題の設問番号
  let quizRight = $state(0);
  let quizTotal = $state(0);
  let finalRight = $state(0);
  let selected = $state([]);

  let stage = $derived(STAGES[si]);
  let question = $derived(stage.questions[qi]);
  let finalCo = COMPANIES[FINAL.company];
  let flagIds = Object.keys(FINAL.flags);

  let hits = $derived(selected.filter((id) => FINAL.flags[id]).length);
  let wrongs = $derived(selected.filter((id) => !FINAL.flags[id]).length);
  let missedIds = $derived(flagIds.filter((id) => !selected.includes(id)));
  let pickScore = $derived(Math.max(0, hits - wrongs));
  let allMax = STAGES.reduce((a, s) => a + s.questions.length, 0) + flagIds.length + FINAL.questions.length;
  let allScore = $derived(quizRight + pickScore + finalRight);
  let rank = $derived(RANKS.find((r) => allScore / allMax >= r.min));

  function start() {
    si = 0; qi = 0; fqi = 0; quizRight = 0; quizTotal = 0; finalRight = 0; selected = [];
    screen = 'stage';
  }
  function answered(ok) {
    quizTotal++;
    if (ok) quizRight++;
    if (qi + 1 < stage.questions.length) qi++;
    else if (si + 1 < STAGES.length) { si++; qi = 0; }
    else screen = 'pick';
    scrollTo({ top: 0, behavior: 'smooth' });
  }
  function toggle(id) {
    selected = selected.includes(id) ? selected.filter((x) => x !== id) : [...selected, id];
  }
  function finalAnswered(ok) {
    if (ok) finalRight++;
    if (fqi + 1 < FINAL.questions.length) fqi++;
    else screen = 'result';
    scrollTo({ top: 0, behavior: 'smooth' });
  }
  // 撮影用: ?at=stage3 / ?at=pick / ?at=reveal でその画面から始める
  const at = new URLSearchParams(location.search).get('at');
  if (at?.startsWith('stage')) { screen = 'stage'; si = Number(at.slice(5)) - 1; }
  if (at === 'pick' || at === 'reveal') { screen = at; selected = ['cash', 'devland', 'loan_rel', 'dist', 'bldg']; }

  const label = (id) => [...finalCo.items, ...(finalCo.flows ?? [])].find((i) => i.id === id)?.label;
</script>

<main>
  {#if screen === 'title'}
    <section class="title">
      <p class="kicker">架空の会社で練習する</p>
      <h1>バランスシート探偵</h1>
      <p class="lead">
        「BSが読める人なら、こんなのに投資しない」<br />
        そう言える側になるために、5段階のクイズでBSの読み方を覚え、<br />
        最後に<b>年7%をうたう架空の不動産ファンド</b>のBSを見抜く。
      </p>
      <button class="go" onclick={start}>はじめる</button>
      <p class="note">登場する会社・数字はすべて架空です。仕組みは学習用に単純化しています。</p>
    </section>

  {:else if screen === 'stage'}
    <header class="bar">
      <span>段階 {si + 1} / {STAGES.length}</span>
      <span class="dots">{#each STAGES as _, i}<i class:done={i < si} class:now={i === si}></i>{/each}</span>
      <span>正解 {quizRight} / {quizTotal}</span>
    </header>
    <div class="layout">
      <div class="sheets" class:two={stage.companies.length > 1}>
        {#each stage.companies as key (key)}
          <BalanceSheet company={COMPANIES[key]} highlight={question.highlight} compact={stage.companies.length > 1} />
        {/each}
      </div>
      <div class="panel">
        <h2>{stage.title}</h2>
        <div class="lesson">{#each stage.lesson as p}<p>{p}</p>{/each}</div>
        <p class="qno">問 {qi + 1} / {stage.questions.length}</p>
        {#key `${si}-${qi}`}
          <Quiz {question} onDone={answered} />
        {/key}
      </div>
    </div>

  {:else if screen === 'pick' || screen === 'reveal'}
    <header class="bar final"><span>最終問題</span><span>このファンド、怪しい？</span></header>
    <div class="layout">
      <div class="sheets">
        <BalanceSheet
          company={finalCo}
          selectable={screen === 'pick'}
          {selected}
          onToggle={toggle}
          reveal={screen === 'reveal' ? FINAL : null}
        />
      </div>
      <div class="panel">
        {#if screen === 'pick'}
          <h2>怪しいところを全部クリック</h2>
          <div class="lesson">{#each FINAL.intro as p}<p>{p}</p>{/each}</div>
          <p class="muted">選んだ数:{selected.length}(もう一度押すと外れる)。怪しくないところを選ぶと減点。</p>
          <button class="go" disabled={!selected.length} onclick={() => (screen = 'reveal')}>判定</button>
        {:else}
          <h2>答え合わせ</h2>
          <p class="score">見抜いた {hits} / {flagIds.length}<span>・余計に選んだ {wrongs}</span></p>
          <ul class="reasons">
            {#each flagIds as id}
              <li class:got={selected.includes(id)}>
                <b>{selected.includes(id) ? '◎' : '見落とし'} {label(id)}</b>
                <p>{FINAL.flags[id]}</p>
              </li>
            {/each}
            {#each selected.filter((id) => !FINAL.flags[id]) as id}
              <li class="over"><b>× {label(id)}</b><p>{FINAL.neutral[id]}</p></li>
            {/each}
          </ul>
          <button class="go" onclick={() => (screen = 'finalq')}>仕上げの3問へ →</button>
        {/if}
      </div>
    </div>

  {:else if screen === 'finalq'}
    <header class="bar final"><span>仕上げ {fqi + 1} / {FINAL.questions.length}</span><span>ゆめみ大家クラブ</span></header>
    <div class="layout">
      <div class="sheets"><BalanceSheet company={finalCo} highlight={FINAL.questions[fqi].highlight} /></div>
      <div class="panel">
        {#key fqi}<Quiz question={FINAL.questions[fqi]} onDone={finalAnswered} />{/key}
      </div>
    </div>

  {:else}
    <section class="title result">
      <p class="kicker">結果</p>
      <h1>{rank.name}</h1>
      <p class="lead">{rank.text}</p>
      <table>
        <tbody>
          <tr><td>段階クイズ</td><td>{quizRight} / {quizTotal}</td></tr>
          <tr><td>怪しい所を見抜いた</td><td>{hits} / {flagIds.length}(余計 {wrongs})</td></tr>
          {#if missedIds.length}<tr><td>見落とし</td><td>{missedIds.map(label).join('、')}</td></tr>{/if}
          <tr><td>仕上げ</td><td>{finalRight} / {FINAL.questions.length}</td></tr>
          <tr class="sum"><td>合計</td><td>{allScore} / {allMax}</td></tr>
        </tbody>
      </table>
      <button class="go" onclick={start}>もう一度</button>
    </section>
  {/if}
</main>

<style>
  main { max-width: 1180px; margin: 0 auto; padding: 20px 16px 60px; }
  .title { min-height: 80vh; display: flex; flex-direction: column; align-items: center; justify-content: center; text-align: center; }
  .kicker { letter-spacing: 0.3em; font-size: 0.8rem; color: var(--muted); margin: 0; }
  h1 { font-family: var(--serif); font-size: clamp(2.2rem, 7vw, 4rem); margin: 10px 0 18px; letter-spacing: 0.08em; }
  .lead { line-height: 2; max-width: 36em; }
  .note, .muted { font-size: 0.8rem; color: var(--muted); }
  .go { font: inherit; font-weight: 900; font-size: 1.05rem; padding: 12px 34px; margin-top: 18px; border: none; border-radius: 999px; background: var(--ink); color: var(--paper); cursor: pointer; transition: transform .15s; }
  .go:hover:not(:disabled) { transform: translateY(-2px); }
  .go:disabled { opacity: 0.35; cursor: default; }
  .bar { display: flex; justify-content: space-between; align-items: center; gap: 10px; font-size: 0.85rem; padding: 8px 2px 14px; color: var(--muted); }
  .bar.final { color: var(--bad); font-weight: 700; }
  .dots { display: flex; gap: 6px; }
  .dots i { width: 22px; height: 6px; border-radius: 3px; background: var(--rule); }
  .dots i.done { background: var(--eq); }
  .dots i.now { background: var(--ink); }
  .layout { display: grid; grid-template-columns: minmax(0, 1.15fr) minmax(0, 1fr); gap: 22px; align-items: start; }
  .layout:has(.sheets.two) { grid-template-columns: minmax(0, 1.7fr) minmax(0, 1fr); }
  .sheets { display: grid; gap: 12px; position: sticky; top: 12px; }
  .sheets.two { grid-template-columns: 1fr 1fr; }
  .panel h2 { font-family: var(--serif); margin: 0 0 8px; font-size: 1.4rem; }
  .lesson { background: var(--paper); border: 1px solid var(--rule); border-radius: 8px; padding: 4px 14px; font-size: 0.9rem; line-height: 1.8; }
  .qno { font-size: 0.8rem; color: var(--muted); margin: 16px 0 4px; }
  .score { font-size: 1.3rem; font-weight: 900; }
  .score span { font-size: 0.9rem; font-weight: 400; color: var(--muted); }
  .reasons { list-style: none; padding: 0; display: flex; flex-direction: column; gap: 8px; }
  .reasons li { border-left: 4px dashed var(--bad); padding: 6px 12px; background: var(--paper); border-radius: 0 6px 6px 0; }
  .reasons li.got { border-left-style: solid; }
  .reasons li.over { border-left-color: var(--muted); }
  .reasons p { margin: 4px 0 0; font-size: 0.86rem; line-height: 1.7; }
  table { border-collapse: collapse; margin-top: 10px; text-align: left; }
  td { padding: 6px 14px; border-bottom: 1px solid var(--rule); }
  .sum td { font-weight: 900; }
  @media (max-width: 860px) {
    .layout { grid-template-columns: 1fr; }
    .sheets { position: static; }
    .sheets.two { grid-template-columns: 1fr; }
  }
</style>

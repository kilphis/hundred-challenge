<script>
  // 1問ぶんのカード。選択肢は表示のたびに順番を混ぜる。答えたら解説と「次へ」。
  // 問題が変わるときは親が {#key} で作り直す前提。
  let { question, onDone } = $props();

  let picked = $state(null);
  let order = $derived.by(() => {
    const idx = question.choices.map((_, i) => i);
    for (let i = idx.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [idx[i], idx[j]] = [idx[j], idx[i]];
    }
    return idx;
  });
  let correct = $derived(picked === question.answer);
</script>

<div class="quiz">
  <p class="q">{question.q}</p>
  <div class="choices">
    {#each order as i (question.q + i)}
      <button
        class="choice"
        class:ok={picked !== null && i === question.answer}
        class:ng={picked === i && i !== question.answer}
        disabled={picked !== null}
        onclick={() => (picked = i)}
      >
        {question.choices[i]}
      </button>
    {/each}
  </div>

  {#if picked !== null}
    <div class="explain" class:good={correct}>
      <b>{correct ? '正解' : 'ちがう'}</b>
      <p>{question.explain}</p>
      <button class="next" onclick={() => onDone(correct)}>次へ →</button>
    </div>
  {/if}
</div>

<style>
  .q { font-weight: 700; font-size: 1.02rem; line-height: 1.7; margin: 0 0 12px; }
  .choices { display: flex; flex-direction: column; gap: 8px; }
  .choice {
    font: inherit; text-align: left; padding: 10px 14px; border-radius: 8px; line-height: 1.5;
    border: 1.5px solid var(--rule); background: var(--paper); color: var(--ink); cursor: pointer; transition: border-color .15s, transform .15s;
  }
  .choice:hover:not(:disabled) { border-color: var(--ink); transform: translateX(3px); }
  .choice:disabled { cursor: default; }
  .choice.ok { border-color: var(--eq); background: var(--eq-bg); font-weight: 700; }
  .choice.ng { border-color: var(--bad); background: var(--bad-bg); }
  .explain { margin-top: 14px; padding: 12px 14px; border-left: 4px solid var(--bad); background: var(--bad-bg); border-radius: 0 8px 8px 0; animation: in .25s ease-out; }
  .explain.good { border-color: var(--eq); background: var(--eq-bg); }
  .explain p { margin: 6px 0 10px; line-height: 1.75; }
  .next { font: inherit; font-weight: 700; padding: 8px 18px; border: none; border-radius: 6px; background: var(--ink); color: var(--paper); cursor: pointer; }
  @keyframes in { from { opacity: 0; transform: translateY(6px); } }
</style>

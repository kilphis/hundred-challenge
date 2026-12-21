<script lang="ts">
  import { app } from '../lib/state.svelte'
  import { ACCENTS } from '../lib/defs'

  const labels = ['鼻歌を録音', 'メロディ解析', 'アレンジ', '書き出し']
  const active = $derived(app.exported ? 4 : app.phase === 'rec' ? 0 : app.phase === 'analyzing' ? 1 : 2)
  const steps = $derived(
    labels.map((t, i) => ({ n: i < active ? '✓' : String(i + 1), t, done: i < active, act: i === active })),
  )
  const lit = $derived(Math.round(app.level * 6))
</script>

<nav>
  <div>
    <div class="logo">ハムクラフト</div>
    <div class="sub">鼻歌からゲーム音楽をつくる</div>
  </div>

  <div class="group">
    <div class="sub cap">制作ステップ</div>
    {#each steps as s}
      <div class="step" class:act={s.act} class:done={s.done}>
        <span class="num">{s.n}</span><span class="t">{s.t}</span>
      </div>
    {/each}
  </div>

  <div class="group songs">
    <div class="sub cap">保存した曲</div>
    {#each app.projects as p (p.id)}
      <div class="song" class:cur={p.id === app.id}>
        <button class="open" onclick={() => app.open(p.id)} aria-current={p.id === app.id}>{p.name || '(名前なし)'}</button>
        <button class="del" aria-label="{p.name}を削除" onclick={() => app.remove(p.id)}>×</button>
      </div>
    {/each}
    <button class="new" onclick={() => app.newSong()}>＋ 新しい曲</button>
  </div>

  <div class="dev">
    <label class="sub" for="mic">入力デバイス</label>
    <select id="mic" bind:value={app.micId} onfocus={() => app.refreshMics()} disabled={app.phase === 'rec'}>
      <option value="">既定のマイク</option>
      {#each app.mics.filter((m) => m.id && m.id !== 'default') as m}<option value={m.id}>{m.label}</option>{/each}
    </select>
    <div class="meter" aria-hidden="true">
      {#each [6, 10, 14, 18, 22, 26] as h, i}<span style="height:{h * 0.7}px" class:on={i < lit}></span>{/each}
    </div>
    <div class="swatches" role="group" aria-label="テーマ色">
      {#each ACCENTS as c}
        <button class="sw" aria-label="テーマ色 {c}" aria-pressed={app.accent === c} style="background:{c}" onclick={() => (app.accent = c)}></button>
      {/each}
    </div>
  </div>
</nav>

<style>
  nav { flex: 1 1 220px; max-width: 220px; padding: 20px; border-right: 1px solid var(--line); display: flex; flex-direction: column; gap: 26px; }
  .logo { font: 26px/1.1 var(--dot); color: var(--accent); }
  .sub { font-size: 12px; color: var(--sub); }
  .logo + .sub { margin-top: 4px; }
  .group { display: flex; flex-direction: column; gap: 10px; }
  .cap { letter-spacing: 0.08em; }
  .step { display: flex; align-items: center; gap: 12px; font-size: 14px; color: var(--text2); }
  .step.act { color: var(--text); }
  .num { width: 28px; height: 28px; border-radius: 50%; border: 2px solid var(--bd2); display: flex; align-items: center; justify-content: center; font-size: 13px; font-weight: 700; color: var(--sub); flex: none; }
  .act .num { border-color: var(--accent); color: var(--accent); }
  .done .num { background: var(--accent); border-color: var(--accent); color: var(--ink); }
  .songs { gap: 4px; }
  .song { display: flex; align-items: center; border-radius: 8px; }
  .song.cur { background: var(--chip); }
  .open { flex: 1; min-width: 0; text-align: left; padding: 9px 12px; border: 0; background: transparent; font-size: 14px; color: var(--text2); overflow: hidden; text-overflow: ellipsis; white-space: nowrap; min-height: 40px; }
  .cur .open { color: var(--text); }
  .del { width: 36px; height: 36px; border: 0; background: transparent; color: var(--sub); font-size: 16px; border-radius: 8px; }
  .del:hover { color: var(--rec); }
  .new { text-align: left; padding: 9px 12px; border: 1px dashed var(--bd2); border-radius: 8px; background: transparent; font-size: 13px; color: var(--sub); margin-top: 4px; min-height: 40px; }
  .dev { margin-top: auto; padding: 12px; border: 1px solid var(--line); border-radius: 10px; background: var(--card); display: flex; flex-direction: column; gap: 8px; }
  select { width: 100%; background: var(--chip); color: var(--text); border: 1px solid var(--bd2); border-radius: 8px; padding: 8px; font: inherit; font-size: 13px; min-height: 36px; }
  .meter { display: flex; gap: 3px; align-items: flex-end; height: 18px; }
  .meter span { flex: 1; background: var(--bd2); border-radius: 1px; }
  .meter span.on { background: var(--accent); }
  .swatches { display: flex; gap: 10px; margin-top: 4px; }
  .sw { width: 24px; height: 24px; border-radius: 50%; border: 2px solid transparent; padding: 0; }
  .sw[aria-pressed='true'] { border-color: var(--text); }
  @media (max-width: 1100px) { nav { max-width: none; flex: 1 1 100%; border-right: 0; border-bottom: 1px solid var(--line); flex-direction: row; flex-wrap: wrap; } .dev { margin-top: 0; } }
</style>

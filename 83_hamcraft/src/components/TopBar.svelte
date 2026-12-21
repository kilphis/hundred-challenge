<script lang="ts">
  import { app } from '../lib/state.svelte'
  import { keyLabel } from '../lib/theory'

  let open = $state(false)
  const bars = $derived(Math.max(1, Math.min(4, Math.ceil(Math.max(0, ...app.notes.map((n) => n.t + n.len)) / 4 - 1e-6))))
  const saved = $derived(app.savedAt ? new Date(app.savedAt).toLocaleTimeString('ja-JP', { hour: '2-digit', minute: '2-digit' }) + ' に自動保存' : '自動保存')
  const pick = (f: () => unknown) => { open = false; void f() }
</script>

<svelte:window onclick={(e) => { if (!(e.target as HTMLElement).closest('.export')) open = false }} />

<header>
  <div class="left">
    <h1><input type="text" aria-label="曲の名前" bind:value={app.name} maxlength="30" /></h1>
    <span class="sub2">ステージ1 ・ {saved}</span>
  </div>
  <div class="right">
    <span class="pill">BPM {app.tempo}</span>
    <span class="pill">キー {keyLabel(app.analysis.keyPc, app.analysis.minor)}</span>
    <span class="pill">メロディ {bars}小節 ・ 全16小節</span>
    <div class="export">
      <button class="primary" aria-haspopup="menu" aria-expanded={open} disabled={!!app.busy} onclick={() => (open = !open)}>
        <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 4v11m0 0l-4-4m4 4l4-4M5 20h14" /></svg>
        {app.busy || '書き出し'}
      </button>
      {#if open}
        <div class="menu" role="menu">
          <button role="menuitem" onclick={() => pick(() => app.exportWav())}>WAV(音声ファイル)</button>
          <button role="menuitem" onclick={() => pick(() => app.exportMidi())}>MIDI(.mid・DAW で編集)</button>
          <p>ミュート中のトラックは入りません</p>
        </div>
      {/if}
    </div>
  </div>
</header>

<style>
  header { display: flex; flex-wrap: wrap; align-items: center; justify-content: space-between; gap: 12px; padding: 12px 24px; border-bottom: 1px solid var(--line); background: var(--bar); }
  .left { display: flex; align-items: baseline; gap: 14px; flex-wrap: wrap; }
  h1 input { font: 700 20px 'Noto Sans JP', sans-serif; color: var(--text); background: transparent; border: 1px solid transparent; border-radius: 8px; padding: 2px 8px; margin-left: -8px; width: 14em; max-width: 60vw; }
  h1 input:hover, h1 input:focus { border-color: var(--bd2); }
  .sub2 { font-size: 13px; color: var(--sub); }
  .right { display: flex; align-items: center; gap: 10px; flex-wrap: wrap; }
  .primary { display: flex; align-items: center; gap: 8px; padding: 10px 18px; font-size: 14px; min-height: 44px; }
  .export { position: relative; }
  .menu { position: absolute; right: 0; top: calc(100% + 6px); z-index: 10; width: 260px; background: var(--card); border: 1px solid var(--bd2); border-radius: 10px; padding: 6px; box-shadow: 0 8px 24px #0008; }
  .menu button { display: block; width: 100%; text-align: left; padding: 11px 12px; border: 0; background: transparent; border-radius: 8px; font-size: 14px; }
  .menu button:hover { background: var(--chip2); }
  .menu p { margin: 4px 12px 6px; font-size: 12px; color: var(--sub); }
</style>

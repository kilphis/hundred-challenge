<script lang="ts">
  import { app } from '../lib/state.svelte'

  const rec = $derived(app.phase === 'rec')
  const busy = $derived(app.phase === 'analyzing')
  const mmss = (s: number) => String(Math.floor(s / 60)).padStart(2, '0') + ':' + String(Math.floor(s) % 60).padStart(2, '0')
  const bars = $derived(
    rec ? app.recBars : app.analysis.env.length ? app.analysis.env : [],
  )
  const status = $derived(
    rec ? `録音中 ${mmss(app.recSec)}` : busy ? '解析中…' : app.sample ? '見本のメロディ' : app.analysis.notes.length ? `録音済み ${mmss(app.analysis.durationSec)}` : '未録音',
  )
  const label = $derived(rec ? '停止して解析' : '録音する')
  const has = $derived(app.analysis.notes.length > 0)
  let file: HTMLInputElement
</script>

<section class="card">
  <div class="row">
    <h2>① 鼻歌を録音</h2>
    <span class="status" role="status">{#if rec}<i class="dot"></i>{/if}{status}</span>
  </div>
  <div class="main">
    <div class="rec">
      <button class="rbtn" class:on={rec} aria-label={label} disabled={busy} onclick={() => app.toggleRec()}>
        {#if rec}
          <svg width="30" height="30" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><rect x="5" y="5" width="14" height="14" rx="2" /></svg>
        {:else}
          <svg width="34" height="34" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="9" y="3" width="6" height="11" rx="3" /><path d="M5 11a7 7 0 0 0 14 0M12 18v3" /></svg>
        {/if}
      </button>
      <span class="lab">{label}</span>
    </div>
    <div class="right">
      <div class="wave" class:live={rec} aria-hidden="true">
        {#each bars as v, i}<span class="bar" style="height:{Math.round(8 + v * 62)}px;{rec ? `animation-delay:${(i % 9) * 0.09}s` : ''}"></span>{/each}
        {#if !bars.length}<em>ここに声の大きさが出ます</em>{/if}
      </div>
      <div class="tags">
        <span class="tag">長さ {has ? mmss(app.analysis.durationSec) : '—'}</span>
        <span class="tag">検出した音 {has ? app.notes.length + '個' : '—'}</span>
        <span class="tag">推定テンポ {has ? app.analysis.bpm + ' BPM' : '—'}</span>
        <span class="tag">音程のズレ {has ? '平均 ±' + app.analysis.centsDev + ' セント' : '—'}</span>
      </div>
      <div class="tags">
        <button class="ghost" onclick={() => file.click()} disabled={rec || busy}>音声ファイルから</button>
        <button class="ghost" onclick={() => app.loadDemo()} disabled={rec || busy}>見本のメロディ</button>
        <input bind:this={file} type="file" accept="audio/*" hidden onchange={(e) => { const f = e.currentTarget.files?.[0]; if (f) void app.loadFile(f); e.currentTarget.value = '' }} />
      </div>
    </div>
  </div>
  {#if app.error}<p class="err" role="alert">{app.error}</p>{/if}
  {#if !rec && !has && !app.error}<p class="hint">マイクに向かって「ん〜〜」と4小節ぶん(8秒ほど)歌ってください。最初の4小節がAメロになります。</p>{/if}
</section>

<style>
  .card { gap: 14px; }
  .status { font-size: 13px; color: var(--text2); display: flex; align-items: center; gap: 8px; }
  .dot { width: 10px; height: 10px; border-radius: 50%; background: var(--rec); animation: blink 0.8s ease-in-out infinite alternate; }
  .main { display: flex; gap: 24px; align-items: center; flex-wrap: wrap; }
  .rec { display: flex; flex-direction: column; align-items: center; gap: 8px; width: 120px; }
  .rbtn { width: 84px; height: 84px; border-radius: 50%; border: 4px solid #4a2a55; background: var(--rec); color: var(--ink); display: flex; align-items: center; justify-content: center; padding: 0; }
  .rbtn.on { background: var(--text); border-color: var(--rec); }
  .lab { font-size: 13px; font-weight: 500; }
  .right { flex: 1 1 320px; min-width: 0; display: flex; flex-direction: column; gap: 12px; }
  .wave { height: 84px; display: flex; align-items: center; gap: 2px; color: var(--accent); }
  .wave.live { color: var(--pink); }
  .bar { flex: 1 1 0; min-width: 2px; border-radius: 2px; background: currentColor; }
  .live .bar { animation: wv 0.8s ease-in-out infinite alternate; }
  .wave em { font-size: 13px; color: var(--sub); font-style: normal; }
  .tags { display: flex; gap: 10px; flex-wrap: wrap; }
  .ghost { padding: 6px 14px; border: 1px solid var(--bd2); border-radius: 8px; background: transparent; font-size: 13px; color: var(--text2); min-height: 36px; }
  .err { margin: 0; padding: 10px 12px; border-radius: 8px; background: #3a1830; color: #ffc2d4; font-size: 13px; }
  .hint { margin: 0; font-size: 13px; color: var(--sub); }
  @keyframes wv { from { transform: scaleY(0.6); } to { transform: scaleY(1); } }
  @keyframes blink { from { opacity: 1; } to { opacity: 0.35; } }
</style>

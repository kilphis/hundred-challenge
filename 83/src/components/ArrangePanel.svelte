<script lang="ts">
  import { app } from '../lib/state.svelte'
  import { SCENES, STYLES } from '../lib/defs'
</script>

<section class="panel">
  <h2>③ アレンジ設定</h2>
  <div class="sub">シーン</div>
  <div class="chips" role="group" aria-label="シーン">
    {#each SCENES as n, i}<button class="chip" aria-pressed={app.scene === i} onclick={() => (app.scene = i)}>{n}</button>{/each}
  </div>
  <div class="sub top">音色スタイル</div>
  <div class="chips" role="group" aria-label="音色スタイル">
    {#each STYLES as n, i}<button class="chip" aria-pressed={app.style === i} onclick={() => (app.style = i)}>{n}</button>{/each}
  </div>
  <div class="sliders">
    <label><span class="lh"><span>テンポ</span><span class="v">{app.tempo} BPM</span></span>
      <input type="range" min="70" max="200" bind:value={app.tempo} /></label>
    <label><span class="lh"><span>明るさ(暗い〜明るい)</span><span class="v">{app.bright}</span></span>
      <input type="range" min="0" max="100" bind:value={app.bright} /></label>
    <label><span class="lh"><span>激しさ</span><span class="v">{app.intense}</span></span>
      <input type="range" min="0" max="100" bind:value={app.intense} /></label>
  </div>
  <button class="primary gen" onclick={() => app.regenerate()}>別のアレンジで再生成する</button>
</section>

<style>
  .panel { display: flex; flex-direction: column; gap: 12px; }
  .sub { font-size: 12px; color: var(--sub); }
  .top { margin-top: 4px; }
  .chips { display: flex; flex-wrap: wrap; gap: 8px; }
  .sliders { display: flex; flex-direction: column; gap: 12px; margin-top: 6px; }
  label { display: flex; flex-direction: column; gap: 4px; font-size: 13px; }
  .lh { display: flex; justify-content: space-between; }
  .v { color: var(--text2); }
  .gen { padding: 13px; font-size: 15px; margin-top: 4px; min-height: 48px; }
</style>

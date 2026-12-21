<script lang="ts">
  import { app } from '../lib/state.svelte'

  const mmss = (v: number) => String(Math.floor(v / 60)).padStart(2, '0') + ':' + String(Math.floor(v) % 60).padStart(2, '0')
  const cur = $derived((app.beat * 60) / app.tempo)
  const pct = $derived((app.beat / app.song.beats) * 100)
</script>

<footer>
  <button class="play" aria-label={app.playing && !app.preview ? '一時停止' : '再生'} onclick={() => app.togglePlay()}>
    {#if app.playing && !app.preview}
      <svg width="22" height="22" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><rect x="6" y="5" width="4" height="14" rx="1" /><rect x="14" y="5" width="4" height="14" rx="1" /></svg>
    {:else}
      <svg width="22" height="22" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><polygon points="7,4 20,12 7,20" /></svg>
    {/if}
  </button>
  <span class="time">{mmss(cur)} / {mmss(app.seconds)}</span>
  <input class="seek" type="range" min="0" max={app.song.beats} step="0.25" value={app.beat} style="--p:{pct}%"
    aria-label="再生位置" oninput={(e) => app.seek(Number(e.currentTarget.value))} disabled={app.preview} />
  <button class="loop" aria-pressed={app.loop} onclick={() => app.setLoop(!app.loop)}>ループ再生 {app.loop ? 'オン' : 'オフ'}</button>
  <label class="vol"><span>マスター</span>
    <input type="range" min="0" max="1" step="0.01" bind:value={app.volume} aria-label="マスター音量" /></label>
</footer>

<style>
  footer { position: sticky; bottom: 0; display: flex; flex-wrap: wrap; align-items: center; gap: 20px; padding: 12px 24px; border-top: 1px solid var(--line); background: var(--bar); }
  .play { width: 48px; height: 48px; border-radius: 50%; border: 0; background: var(--accent); color: var(--ink); display: flex; align-items: center; justify-content: center; padding: 0; flex: none; }
  .time { font: 20px var(--dot); flex: none; min-width: 7.5em; }
  .seek { flex: 1 1 240px; min-width: 200px; -webkit-appearance: none; appearance: none; height: 6px; border-radius: 3px; background: linear-gradient(to right, var(--accent) var(--p), var(--line) var(--p)); margin: 0; }
  .seek::-webkit-slider-thumb { -webkit-appearance: none; width: 16px; height: 16px; border-radius: 50%; background: var(--text); border: 0; }
  .seek::-moz-range-thumb { width: 16px; height: 16px; border-radius: 50%; background: var(--text); border: 0; }
  .loop { flex: none; font-size: 13px; color: var(--text2); background: transparent; border: 1px solid var(--bd2); border-radius: 8px; padding: 8px 12px; min-height: 40px; }
  .loop[aria-pressed='true'] { border-color: var(--accent); color: var(--text); }
  .vol { display: flex; align-items: center; gap: 10px; font-size: 13px; color: var(--text2); flex: none; }
  .vol input { width: 90px; }
</style>

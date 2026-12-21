<script lang="ts">
  import { app } from '../lib/state.svelte'
  import { BEATS_PER_BAR } from '../lib/defs'

  const bar = $derived(app.playing || app.beat > 0 ? Math.min(15, Math.floor(app.beat / BEATS_PER_BAR)) : -1)
  const sec = $derived(app.song.sections.findIndex((s) => bar * BEATS_PER_BAR >= s.start && bar * BEATS_PER_BAR < s.start + s.bars * BEATS_PER_BAR))
  const hot = (i: number) => app.song.sections[3] && i >= 10 && i <= 13
</script>

<section class="card">
  <div class="row">
    <h2>曲の構成</h2>
    <span class="sub2">全 16 小節 ・ 鼻歌のメロディをもとに自動で展開</span>
  </div>
  <div class="secs">
    {#each app.song.sections as s, i}
      <div class="sec" class:chorus={i === 3} class:now={i === sec} style="flex:{s.bars}">
        <b>{s.name}</b><span>{s.detail}</span>
      </div>
    {/each}
  </div>
  <div class="sub cap">コード進行(1マス=1小節)</div>
  <div class="chords">
    {#each app.song.chords as c, i}
      <div class="ch" class:hot={hot(i)} class:now={i === bar}>{c.name}</div>
    {/each}
  </div>
</section>

<style>
  .card { flex: 1 1 auto; }
  .sub2 { font-size: 13px; color: var(--sub); }
  .sub { font-size: 12px; color: var(--sub); margin-top: 6px; }
  .secs { display: flex; gap: 6px; height: 96px; }
  .sec { min-width: 0; border-radius: 10px; background: var(--chip2); padding: 12px; display: flex; flex-direction: column; justify-content: space-between; border: 2px solid transparent; }
  .sec b { font-size: 14px; }
  .sec span { font-size: 12px; color: var(--text2); }
  .sec.chorus { background: var(--accent); color: var(--ink); }
  .sec.chorus span { color: var(--ink); }
  .sec.now { border-color: var(--text); }
  .chords { display: grid; grid-template-columns: repeat(16, minmax(0, 1fr)); gap: 4px; }
  .ch { padding: 10px 0; border-radius: 6px; text-align: center; font-size: 13px; font-weight: 500; background: var(--chip2); color: #e6e2ff; border: 2px solid transparent; overflow: hidden; }
  .ch.hot { background: var(--accent); color: var(--ink); }
  .ch.now { border-color: var(--text); }
  @media (max-width: 760px) { .chords { grid-template-columns: repeat(8, minmax(0, 1fr)); } }
</style>

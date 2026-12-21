<script lang="ts">
  import { app } from '../lib/state.svelte'
  import { INSTRUMENTS, SCENES, STYLES, TRACKS } from '../lib/defs'

  // 各トラックの中身を、8つに区切ったブロックで見せる(音のある区間だけ塗る)
  const blocks = (id: string) => {
    const tr = app.song.tracks.find((t) => t.id === id)!
    const per = app.song.beats / 8
    return Array.from({ length: 8 }, (_, k) => tr.notes.some((n) => n.t < (k + 1) * per && n.t + n.dur > k * per))
  }
  const tracks = $derived(
    TRACKS.map((t, i) => ({
      ...t, color: t.id === 'm' ? app.accent : t.color,
      inst: INSTRUMENTS[app.style][i].label, muted: !!app.muted[t.id], on: blocks(t.id),
    })),
  )
</script>

<section class="panel">
  <div class="head">
    <h2>④ トラック</h2>
    <span class="sub">{SCENES[app.scene]} × {STYLES[app.style]} ・ v{app.seed}</span>
  </div>
  {#each tracks as t (t.id)}
    <div class="trk" class:muted={t.muted}>
      <span class="bar" style="background:{t.color}"></span>
      <div class="nm"><div class="n">{t.name}</div><div class="i">{t.inst}</div></div>
      <div class="blocks" aria-hidden="true">
        {#each t.on as on, k}{#if on}<span style="left:{k * 12.5}%;background:{t.color}"></span>{/if}{/each}
      </div>
      <button class="m" aria-pressed={t.muted} aria-label="{t.name}をミュート" onclick={() => app.toggleMute(t.id)}>M</button>
    </div>
  {/each}
</section>

<style>
  .panel { display: flex; flex-direction: column; gap: 10px; }
  .head { display: flex; justify-content: space-between; align-items: baseline; gap: 8px; }
  .sub { font-size: 12px; color: var(--sub); }
  .trk { display: flex; align-items: center; gap: 10px; padding: 8px 10px; border-radius: 10px; background: var(--card); border: 1px solid var(--line); }
  .trk.muted { opacity: 0.45; }
  .bar { width: 8px; height: 32px; border-radius: 3px; flex: none; }
  .nm { flex: 1 1 0; min-width: 0; }
  .n { font-size: 14px; font-weight: 500; }
  .i { font-size: 12px; color: var(--sub); white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
  .blocks { width: 84px; height: 22px; position: relative; flex: none; }
  .blocks span { position: absolute; top: 4px; height: 14px; width: 10%; border-radius: 2px; opacity: 0.85; }
  .m { width: 44px; height: 44px; flex: none; border-radius: 8px; border: 1px solid var(--bd2); background: transparent; font-size: 13px; font-weight: 700; padding: 0; color: #e6e2ff; }
  .m[aria-pressed='true'] { background: var(--warn); border-color: var(--warn); color: var(--ink); }
</style>

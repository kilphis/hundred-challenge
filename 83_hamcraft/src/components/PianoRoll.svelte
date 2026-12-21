<script lang="ts">
  import { app } from '../lib/state.svelte'
  import { isBlack, noteName, scaleOf } from '../lib/theory'

  const X0 = 44, W = 716, STEPS = 64, SW = W / STEPS, RH = 16, BEATS = 16
  type Drag = { id: number; mode: 'move' | 'resize'; off: number; midi: number }

  let svg: SVGSVGElement
  let frozen = $state<{ lo: number; hi: number } | null>(null)
  let drag: Drag | null = null
  let selected = $state<number | null>(null)

  const range = $derived.by(() => {
    if (frozen) return frozen
    const ms = app.notes.map((n) => n.midi)
    let lo = ms.length ? Math.min(...ms) - 2 : 57
    let hi = ms.length ? Math.max(...ms) + 2 : 76
    while (hi - lo < 13) { hi++; if (hi - lo < 13) lo-- }
    return { lo, hi }
  })
  const rows = $derived(Array.from({ length: range.hi - range.lo + 1 }, (_, i) => range.hi - i))
  const H = $derived(rows.length * RH)
  const scale = $derived(scaleOf(app.analysis.minor))
  const inScale = (m: number) => scale.includes((((m - app.analysis.keyPc) % 12) + 12) % 12)
  const yOf = (m: number) => (range.hi - m) * RH
  const xOf = (beat: number) => X0 + beat * 4 * SW

  const contour = $derived.by(() => {
    let d = '', pen = false, last = -9
    for (const p of app.analysis.contour) {
      if (p.midi < range.lo - 1 || p.midi > range.hi + 1) { pen = false; continue }
      if (p.t - last > 0.6) pen = false
      d += (pen ? 'L' : 'M') + xOf(p.t).toFixed(1) + ' ' + (yOf(p.midi) + RH / 2).toFixed(1) + ' '
      pen = true; last = p.t
    }
    return d
  })

  const A = $derived(app.song.sections[1].start)
  const playX = $derived(app.beat >= A && app.beat < A + BEATS && (app.playing || app.beat > A) ? xOf(app.beat - A) : -1)

  function at(e: PointerEvent) {
    const r = svg.getBoundingClientRect()
    const vx = ((e.clientX - r.left) * 760) / r.width, vy = ((e.clientY - r.top) * H) / r.height
    return { beat: (vx - X0) / (4 * SW), midi: range.hi - Math.floor(vy / RH) }
  }
  const snap = (b: number) => Math.round(b * 4) / 4
  const clamp = (v: number, a: number, b: number) => Math.min(b, Math.max(a, v))

  function down(e: PointerEvent) {
    const p = at(e)
    if (p.beat < 0 || p.beat >= BEATS || p.midi < range.lo || p.midi > range.hi) return
    if (e.button !== 0) return
    const t = clamp(Math.floor(p.beat * 4) / 4, 0, BEATS - 0.25)
    frozen = { ...range }
    const id = app.addNote(t, p.midi, 1)
    selected = id
    app.audition(p.midi)
    const n = app.notes.find((x) => x.id === id)
    drag = { id, mode: 'move', off: p.beat - (n?.t ?? t), midi: p.midi }
    svg.setPointerCapture(e.pointerId)
  }
  function downNote(e: PointerEvent, id: number) {
    if (e.button !== 0) return
    e.stopPropagation()
    const n = app.notes.find((x) => x.id === id)
    if (!n) return
    const p = at(e)
    app.checkpoint()
    frozen = { ...range }
    selected = id
    app.audition(n.midi)
    drag = { id, mode: p.beat > n.t + n.len - 0.25 && n.len > 0.25 ? 'resize' : 'move', off: p.beat - n.t, midi: n.midi }
    svg.setPointerCapture(e.pointerId)
  }
  function move(e: PointerEvent) {
    if (!drag) return
    const p = at(e)
    const n = app.notes.find((x) => x.id === drag!.id)
    if (!n) return
    if (drag.mode === 'resize') {
      app.editNote(n.id, { len: clamp(snap(p.beat - n.t), 0.25, BEATS - n.t) })
    } else {
      const midi = clamp(p.midi, range.lo, range.hi)
      app.editNote(n.id, { t: clamp(snap(p.beat - drag.off), 0, BEATS - n.len), midi })
      if (midi !== drag.midi) { drag.midi = midi; app.audition(midi) }
    }
  }
  function up() { drag = null; frozen = null }
  function key(e: KeyboardEvent) {
    if (selected !== null && (e.key === 'Delete' || e.key === 'Backspace') && !(e.target as HTMLElement).closest('input, select, textarea')) {
      e.preventDefault(); app.removeNote(selected); selected = null
    }
  }
</script>

<svelte:window onkeydown={key} />

<section class="card">
  <div class="row">
    <h2>② メロディ解析</h2>
    <div class="legend">
      <span><i class="ln"></i>鼻歌の音程</span>
      <span><i class="sq"></i>補正したノート</span>
      <button class="ghost" onclick={() => app.togglePreview()} disabled={!app.notes.length || app.phase !== 'idle'}>
        {app.preview ? '■ 止める' : '▶ メロディだけ試聴'}
      </button>
      <button class="ghost" onclick={() => app.undo()} disabled={!app.canUndo}>元に戻す</button>
    </div>
  </div>
  <div class="roll">
    <!-- svelte-ignore a11y_no_noninteractive_element_interactions -->
    <svg bind:this={svg} viewBox="0 0 760 {H}" role="application" aria-label="ピアノロール。空いている所をクリックで音を追加、ドラッグで移動、右端で長さ、ダブルクリックか Delete で削除"
      onpointerdown={down} onpointermove={move} onpointerup={up} onpointercancel={up} oncontextmenu={(e) => e.preventDefault()}>
      {#each rows as m, i (m)}
        <rect x="0" y={i * RH} width="760" height={RH} fill={isBlack(m) ? '#171329' : '#1f1a36'} />
        {#if (((m - app.analysis.keyPc) % 12) + 12) % 12 === 0}<rect x="0" y={i * RH} width="760" height={RH} fill="var(--accent)" opacity="0.1" />{/if}
      {/each}
      {#each Array(17) as _, i}
        <line x1={X0 + i * 4 * SW} y1="0" x2={X0 + i * 4 * SW} y2={H} stroke={i % 4 === 0 ? '#4a4274' : '#2e2850'} />
      {/each}
      {#each rows as m, i (m)}
        <text x="36" y={i * RH + 12} text-anchor="end" font-size="11" fill={inScale(m) ? '#d4cff0' : '#6d6791'}>{noteName(m)}</text>
      {/each}
      {#each app.notes as n (n.id)}
        <rect class="note" class:sel={selected === n.id} x={xOf(n.t) + 1} y={yOf(n.midi) + 2} width={Math.max(4, n.len * 4 * SW - 2)} height="12" rx="3"
          fill="var(--accent)" role="presentation"
          onpointerdown={(e) => downNote(e, n.id)} ondblclick={() => { app.removeNote(n.id); selected = null }}
          oncontextmenu={() => { app.removeNote(n.id); selected = null }} />
      {/each}
      <path d={contour} fill="none" stroke="#ff7aa8" stroke-width="1.6" stroke-linejoin="round" opacity="0.9" pointer-events="none" />
      {#if playX >= 0}<line x1={playX} y1="0" x2={playX} y2={H} stroke="#f2efff" stroke-width="1.5" pointer-events="none" />{/if}
    </svg>
    {#if app.phase === 'rec'}
      <div class="ov">録音中… 停止するとメロディを自動で解析します</div>
    {:else if app.phase === 'analyzing'}
      <div class="ov">解析しています…</div>
    {:else if !app.notes.length}
      <div class="ov soft">まだメロディがありません。録音するか、ここをクリックして音を置けます</div>
    {/if}
  </div>
  <div class="sub">音の長さとピッチを近いドレミに揃えています。ノートはあとから自由に直せます(クリックで追加・ドラッグで移動・右端で長さ・ダブルクリックで削除)。</div>
</section>

<style>
  .card { gap: 12px; }
  .legend { display: flex; gap: 16px; font-size: 13px; color: var(--text2); flex-wrap: wrap; align-items: center; }
  .legend span { display: flex; align-items: center; gap: 6px; }
  .ln { width: 14px; border-top: 2px solid var(--pink); display: inline-block; }
  .sq { width: 14px; height: 8px; border-radius: 2px; background: var(--accent); display: inline-block; }
  .ghost { padding: 6px 14px; border: 1px solid var(--bd2); border-radius: 8px; background: transparent; font-size: 13px; color: var(--text2); min-height: 36px; }
  .roll { position: relative; border-radius: 10px; overflow: hidden; background: #1d1932; }
  svg { width: 100%; height: auto; display: block; touch-action: none; user-select: none; cursor: crosshair; }
  .note { cursor: grab; }
  .note.sel { stroke: var(--text); stroke-width: 1.5; }
  .ov { position: absolute; inset: 0; background: rgba(18, 16, 28, 0.88); display: flex; align-items: center; justify-content: center; font-size: 15px; text-align: center; padding: 16px; }
  .ov.soft { background: transparent; pointer-events: none; color: var(--sub); font-size: 14px; }
</style>

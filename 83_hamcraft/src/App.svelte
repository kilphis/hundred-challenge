<script lang="ts">
  import { app } from './lib/state.svelte'
  import TopBar from './components/TopBar.svelte'
  import Sidebar from './components/Sidebar.svelte'
  import RecordCard from './components/RecordCard.svelte'
  import PianoRoll from './components/PianoRoll.svelte'
  import StructureCard from './components/StructureCard.svelte'
  import ArrangePanel from './components/ArrangePanel.svelte'
  import TrackList from './components/TrackList.svelte'
  import Transport from './components/Transport.svelte'

  // 設定 → 音(ミュート・音色・音量)
  $effect(() => { app.sync() })
  // 曲の中身・テンポが変わったら、鳴らしている最中は位置を保って反映
  $effect(() => { void app.song; void app.tempo; app.resync() })
  // 自動保存
  $effect(() => {
    void [app.name, app.notes.map((n) => [n.t, n.len, n.midi]), app.scene, app.style, app.tempo, app.bright, app.intense, app.seed, app.analysis]
    app.autosave()
  })
  $effect(() => { document.documentElement.style.setProperty('--accent', app.accent) })

  function keys(e: KeyboardEvent) {
    const el = e.target as HTMLElement
    if (el.closest('input[type=text], input:not([type]), select, textarea')) return
    if (e.code === 'Space' && !el.closest('button')) { e.preventDefault(); app.togglePlay() }
    if ((e.metaKey || e.ctrlKey) && e.key === 'z') { e.preventDefault(); app.undo() }
  }
</script>

<svelte:window onkeydown={keys} />

<div class="shell">
  <TopBar />
  <div class="body">
    <Sidebar />
    <main>
      <RecordCard />
      <PianoRoll />
      <StructureCard />
    </main>
    <aside>
      <ArrangePanel />
      <TrackList />
    </aside>
  </div>
  <Transport />
</div>

<style>
  .shell { min-height: 100vh; display: flex; flex-direction: column; }
  .body { display: flex; flex-wrap: wrap; flex: 1; align-items: stretch; }
  main { flex: 999 1 560px; min-width: 0; padding: 20px; display: flex; flex-direction: column; gap: 16px; }
  aside { flex: 1 1 340px; max-width: 380px; padding: 20px; border-left: 1px solid var(--line); display: flex; flex-direction: column; gap: 20px; }
  @media (max-width: 1100px) { aside { max-width: none; border-left: 0; border-top: 1px solid var(--line); } }
</style>

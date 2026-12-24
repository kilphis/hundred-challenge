// 画面の切り替え・通信・毎フレームの更新
import { createScene, loadModel } from './scene.js'
import { MODEL_NAMES } from './actors.js'
import { createControls } from './controls.js'
import { createWorld } from './world.js'
import { lowerArms } from './pose.js'
import { MAX_PLAYERS, PLAYER, ZONE } from './shared/defs.js'

const $ = (id) => document.getElementById(id)
const canvas = $('view')
const scene = await createScene(canvas)
const models = Object.fromEntries(await Promise.all(MODEL_NAMES.map(async (n) => [n, await loadModel(scene.app, n)])))
for (const [name, asset] of Object.entries(models)) if (asset && name.startsWith('player')) lowerArms(asset)
const world = createWorld(scene, models)
const controls = createControls(canvas, () => togglePause())
const sounds = Object.fromEntries(['kick', 'hit', 'trap', 'dash', 'out', 'start', 'win', 'count'].map((n) => [n, new Audio(`sfx/${n}.wav`)]))
const play = (name, volume = 0.5) => { const a = sounds[name].cloneNode(); a.volume = volume; a.play().catch(() => {}) }

let ws = null, myId = null, room = '', lobby = null, rtt = 60, flash = { text: '', until: 0 }, counted = 0

const show = (id) => { for (const p of ['title', 'lobby', 'pause']) $(p).hidden = p !== id; $('hud').hidden = !world.latest }
const say = (text, seconds = 1.5) => { flash = { text, until: performance.now() + seconds * 1000 } }
const send = (m) => ws?.readyState === 1 && ws.send(JSON.stringify(m))
const nameOf = (id) => world.roster.find((p) => p.id === id)?.name ?? '?'

function connect(code) {
  if (!/^[a-z0-9]{4}$/.test(code)) return ($('status').textContent = '部屋の名前は英数字4文字です')
  const name = $('name').value.trim()
  localStorage.setItem('oni-name', name)
  room = code
  history.replaceState(null, '', `?room=${code}`)
  $('status').textContent = 'つないでいます…'
  ws?.close()
  const sock = (ws = new WebSocket(`${location.protocol === 'https:' ? 'wss' : 'ws'}://${location.host}/ws?room=${code}`))
  sock.onopen = () => send({ t: 'join', name })
  sock.onmessage = (e) => sock === ws && receive(JSON.parse(e.data))
  sock.onclose = () => { if (sock === ws) leave('接続が切れました') }
}

function leave(message = '') {
  const sock = ws
  ws = null; sock?.close()
  world.clear(); lobby = null
  $('tags').replaceChildren()
  $('status').textContent = message
  show('title')
}

function receive(m) {
  if (m.t === 'hello') { myId = m.id; $('status').textContent = '' }
  else if (m.t === 'full') leave('この部屋は満員です')
  else if (m.t === 'pong') rtt = performance.now() - m.at
  else if (m.t === 'roster') { world.start(m.players, myId); buildTags(m.players) }
  else if (m.t === 'lobby') showLobby(m)
  else if (m.t === 's') {
    world.push(m)
    for (const ev of m.ev) onEvent(ev)
    if (m.phase === 'count' && Math.ceil(m.wait) !== counted) { counted = Math.ceil(m.wait); if (counted > 0) play('count') }
  }
}

function onEvent({ e, id, by }) {
  if (e === 'kick') { world.kick(id); play('kick', id === myId ? 0.7 : 0.3) }
  if (e === 'trap') play('trap', 0.4)
  if (e === 'dash') play('dash', 0.25)
  if (e === 'hit') { play('hit'); if (id === myId) say('当たった!', 1) }
  if (e === 'out') { play('out'); say(id === myId ? 'アウト…' : `${nameOf(by)} → ${nameOf(id)} アウト`, 2) }
}

function showLobby(m) {
  const before = lobby?.phase
  lobby = m
  if (m.phase === 'lobby') {
    if (before && before !== 'lobby') { world.clear(); $('tags').replaceChildren() }
    $('roomName').textContent = room
    $('members').replaceChildren(...m.members.map((p) => {
      const li = document.createElement('li')
      li.style.setProperty('--c', p.color)
      li.textContent = `${p.name}${p.id === m.host ? '(部屋主)' : ''}${p.id === myId ? ' ← 自分' : ''}`
      return li
    }))
    const host = m.host === myId
    $('size').value = m.size
    $('size').disabled = !host
    $('start').hidden = !host
    $('waiting').textContent = host ? '' : '部屋主が始めるのを待っています'
    if ($('pause').hidden) show('lobby')
  } else {
    if (m.phase === 'count' && before === 'lobby') play('start')
    if (m.phase === 'result') play('win')
    if ($('pause').hidden) show(null)
  }
}

function buildTags(players) {
  $('tags').replaceChildren(...players.map((p) => {
    const d = document.createElement('div')
    d.append(document.createElement('b'), Object.assign(document.createElement('span'), { textContent: p.name }))
    return d
  }))
  $('board').replaceChildren(...players.map((p) => {
    const li = document.createElement('li')
    li.style.setProperty('--c', p.color)
    li.append(p.name, document.createElement('b'))
    li.classList.toggle('me', p.id === myId)
    return li
  }))
}

function hud(view) {
  const { players, snap } = view
  $('hud').hidden = false
  const hearts = (n) => '♥'.repeat(Math.max(0, n))
  players.forEach((p, i) => {
    const li = $('board').children[i], tag = $('tags').children[i]
    li.lastChild.textContent = hearts(p.lives)
    li.classList.toggle('out', p.lives <= 0)
    const at = scene.toScreen(p.x, 2.6, p.z)
    tag.hidden = p.lives <= 0
    tag.style.left = `${at.x}px`; tag.style.top = `${at.y}px`
    tag.firstChild.textContent = hearts(p.lives)
  })
  const alive = players.filter((p) => p.lives > 0).length
  $('clock').textContent = `残り ${alive} 人 / ${Math.floor(snap.time)} 秒${snap.time > ZONE.from && snap.time < ZONE.to ? ' / コートが縮んでいます' : ''}`
  let text = performance.now() < flash.until ? flash.text : ''
  if (snap.phase === 'count') text = String(Math.ceil(snap.wait))
  if (snap.phase === 'result') text = snap.winner === myId ? '優勝!' : snap.winner ? `${nameOf(snap.winner)} の勝ち` : '引き分け'
  $('banner').textContent = text
}

let sendAt = 0, aim = 0
scene.app.on('update', (dt) => {
  const mine = world.mine
  if (mine) {
    const g = scene.groundPoint(controls.mouse.x, controls.mouse.y)
    aim = Math.atan2(g.x - mine.x, g.z - mine.z)
  }
  const input = controls.read(aim)
  const view = world.frame(Math.min(dt, 0.05), input, rtt)
  const self = view && view.me >= 0 && view.players[view.me].lives > 0 ? view.players[view.me] : null
  scene.follow(self?.x ?? 0, self?.z ?? 0, !!self && view.snap.phase !== 'result', dt)
  scene.setZone(view?.snap.zone ?? ZONE.start)
  if (view) hud(view)
  else $('hud').hidden = true
  $('charge').hidden = !(self && self.ball >= 0)
  $('charge').firstChild.style.width = `${controls.charge() * 100}%`
  if ((sendAt += dt) >= 1 / 40) { sendAt = 0; send({ t: 'in', ...input }) }
})
// 裏に回ると毎フレームの送信が止まるので、止まる指示を1回送る
document.addEventListener('visibilitychange', () => document.hidden && send({ t: 'in', ...controls.read(aim), mx: 0, mz: 0, h: false }))
setInterval(() => send({ t: 'ping', at: performance.now() }), 2000)

function togglePause() {
  if (!ws) return
  const open = $('pause').hidden
  window.__devkit?.showMemo(open)
  if (open) show('pause')
  else show(lobby?.phase === 'lobby' ? 'lobby' : null)
}

$('name').value ||= localStorage.getItem('oni-name') ?? ''
$('code').value ||= new URLSearchParams(location.search).get('room') ?? ''
$('create').disabled = $('join').disabled = false // 読み込みが終わってから押せる
$('create').onclick = () => connect(Array.from({ length: 4 }, () => 'abcdefghjkmnpqrstuvwxyz23456789'[Math.floor(Math.random() * 31)]).join(''))
$('join').onclick = () => connect($('code').value.trim().toLowerCase())
$('start').onclick = () => { $('start').blur(); send({ t: 'start' }) }
$('size').append(...Array.from({ length: MAX_PLAYERS - 1 }, (_, i) => new Option(`${i + 2} 人`, i + 2)))
$('size').onchange = (e) => send({ t: 'size', n: Number(e.target.value) })
$('copy').onclick = async () => {
  await navigator.clipboard.writeText(`${location.origin}/?room=${room}`)
  $('copy').textContent = 'コピーしました'
  setTimeout(() => ($('copy').textContent = '招待 URL をコピー'), 1500)
}
$('resume').onclick = togglePause
$('quit').onclick = () => { window.__devkit?.showMemo(false); leave() }
fetch('models/credits.json').then((r) => (r.ok ? r.json() : [])).then((list) => {
  $('credits').replaceChildren(...list.map((c) => {
    const li = document.createElement('li'), a = document.createElement('a')
    Object.assign(a, { href: c.url, target: '_blank', rel: 'noopener', textContent: c.name })
    li.append(a, ` / ${c.author} / ${c.license}`)
    return li
  }))
  if (!list.length) $('credits').textContent = 'まだ取得していません(仮の形で表示中)'
}).catch(() => {})
window.__game = { world, get rtt() { return rtt }, ZONE, PLAYER }

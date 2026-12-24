// node test.mjs : CPU だけで何試合も回して、ルールが壊れていないかを見る
import assert from 'node:assert/strict'
import { BALL, FIELD, PLAYER, TICK } from './public/shared/defs.js'
import { createGame, step } from './public/shared/sim.js'
import { botInput } from './public/shared/bots.js'

let seed = 1
const random = () => ((seed = (seed * 48271) % 2147483647) / 2147483647)

function play(n) {
  const state = createGame(Array.from({ length: n }, (_, i) => ({ id: `b${i}`, name: `b${i}`, bot: true })))
  const memos = new Map(), count = {}
  while (!state.over && state.time < 600) {
    const inputs = new Map(state.players.map((p) => {
      if (!memos.has(p.id)) memos.set(p.id, {})
      return [p.id, botInput(state, p, memos.get(p.id), TICK, random)]
    }))
    for (const e of step(state, inputs, TICK)) count[e.e] = (count[e.e] ?? 0) + 1
    for (const o of [...state.players, ...state.balls]) {
      assert(Number.isFinite(o.x) && Number.isFinite(o.z), '座標が壊れた')
      assert(Math.abs(o.x) <= FIELD.hw + BALL.r && Math.abs(o.z) <= FIELD.hh + BALL.r, 'コートの外に出た')
    }
    for (const p of state.players) {
      assert(p.lives >= 0 && p.lives <= PLAYER.lives)
      if (p.ball >= 0 && p.lives > 0) assert.equal(state.balls[p.ball].holder, p.id, '球の持ち主が食い違う')
    }
  }
  assert(state.over, `${n}人: 10分で決着しない`)
  return { n, time: Math.round(state.time), ...count }
}

for (const n of [2, 4, 8, 10]) for (let i = 0; i < 3; i++) console.log(JSON.stringify(play(n)))
console.log('OK')

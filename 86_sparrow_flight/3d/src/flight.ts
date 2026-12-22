import * as THREE from 'three';
import { BIRD, FLIGHT as F } from './defs';
import type { Pose } from './bird';

// 飛び方: Space を押す「リズム」でモードが決まる。進む向き(上下角)と速さの 2 つだけで動かす簡易モデル。
//   速く連打(バタッ)   → 力強く羽ばたいて上昇
//   一定のリズム(パタパタ) → 高度を保って進む
//   ゆっくり押す         → 弱い羽ばたき。少しずつ下がる
//   押すのをやめる(ヒューン) → 翼を畳んで下向きに滑空。高さを速さに変える。遅くなると失速
export type Mode = 'burst' | 'flutter' | 'slow' | 'glide' | 'stall';
export const MODE_LABEL: Record<Mode, string> = { burst: 'バタッ', flutter: 'パタパタ', slow: 'ゆっくり', glide: 'ヒューン', stall: '失速' };

// 外へ知らせる出来事(効果音・エフェクト用)
export type FlightEvent =
  | { type: 'flap'; mode: 'burst' | 'flutter' | 'slow' }
  | { type: 'good'; combo: number }     // 前の間隔とそろった羽ばたき
  | { type: 'miss'; combo: number }     // リズムが崩れた(それまでのコンボ数)
  | { type: 'launch'; power: number };  // いいリズムのあと羽ばたきをやめた=弾丸の加速(0〜1)

export type Steer = { turn: number; pitch: number }; // -1〜1。turn は左が +

const clamp = (v: number, a: number, b: number) => Math.min(b, Math.max(a, v));
const ease = (t: number) => t * t * (3 - 2 * t);

export class Flight {
  pos = new THREE.Vector3();
  yaw = 0; pitch = 0; speed = F.vStart;
  roll = 0; mode: Mode = 'glide'; rate = F.firstRate;
  private lastTap = -99; private stroke = -1; private strokeDur = 0.2;
  private yawRate = 0; fold = 0; private tail = 0.4;
  private pendingKick = 0;
  combo = 0; private prevDt = 0; private wasFlapping = false;
  onEvent: (e: FlightEvent) => void = () => {};

  constructor() { this.reset(); }
  reset() {
    const s = BIRD.start;
    this.pos.set(s.x, s.y, s.z);
    this.yaw = (s.yawDeg * Math.PI) / 180; this.pitch = 0; this.speed = F.vStart;
    this.roll = 0; this.yawRate = 0; this.lastTap = -99; this.stroke = -1; this.fold = 0;
    this.combo = 0; this.prevDt = 0; this.wasFlapping = false;
  }

  /** Space が押された瞬間(長押しの繰り返しは数えない) */
  tap(now: number) {
    const gap = now - this.lastTap;
    const dt = Math.max(0.06, gap); // 同じフレームに2回来ても割り算が壊れないように
    this.lastTap = now;
    this.judge(dt);
    this.rate = dt < 1.2 ? this.rate * 0.4 + (1 / dt) * 0.6 : F.firstRate;
    this.strokeDur = clamp(dt * 0.9, 0.12, 0.3);
    this.stroke = 0;
    this.pendingKick += this.flapMode() === 'burst' ? F.kick.burst : this.flapMode() === 'flutter' ? F.kick.flutter : F.kick.slow;
    this.onEvent({ type: 'flap', mode: this.flapMode() });
  }
  /** 前の羽ばたきとの間隔がそろっていれば「いいリズム」。続くほどコンボが増える */
  private judge(dt: number) {
    if (dt >= 1.2) { this.combo = 0; this.prevDt = 0; return; }
    if (this.prevDt > 0) {
      if (Math.abs(dt - this.prevDt) <= Math.max(F.goodMin, this.prevDt * F.goodTol)) {
        this.combo++;
        this.pendingKick += F.goodKick * (1 + 0.1 * Math.min(this.combo, F.launch.comboMax));
        this.onEvent({ type: 'good', combo: this.combo });
      } else {
        if (this.combo >= 2) this.onEvent({ type: 'miss', combo: this.combo });
        this.combo = 0;
      }
    }
    this.prevDt = dt;
  }
  private flapMode(): 'burst' | 'flutter' | 'slow' {
    return this.rate >= F.burstRate ? 'burst' : this.rate >= F.flutterRate ? 'flutter' : 'slow';
  }

  forward(out = new THREE.Vector3()) {
    const c = Math.cos(this.pitch);
    return out.set(-Math.sin(this.yaw) * c, Math.sin(this.pitch), -Math.cos(this.yaw) * c);
  }

  update(dt: number, now: number, steer: Steer): Pose {
    const flapping = now - this.lastTap <= F.foldDelay;
    // 羽ばたきをやめた瞬間、いいリズムが続いていたら弾丸の加速(ヒューン)
    if (this.wasFlapping && !flapping && this.combo >= F.launch.minCombo) {
      const power = Math.min(this.combo, F.launch.comboMax) / F.launch.comboMax;
      this.speed += F.launch.base + F.launch.perCombo * Math.min(this.combo, F.launch.comboMax);
      this.onEvent({ type: 'launch', power });
    }
    if (this.wasFlapping && !flapping) { this.combo = 0; this.prevDt = 0; }
    this.wasFlapping = flapping;
    let target: number, drag: number;
    if (flapping) {
      this.mode = this.flapMode();
      target = F.pitchTarget[this.mode];
      drag = F.drag.open;
    } else if (this.speed < F.vMin) {
      this.mode = 'stall'; target = F.pitchTarget.stall; drag = F.drag.open;
    } else {
      this.mode = 'glide';
      const folded = this.speed > F.vFold;
      target = folded ? F.pitchTarget.glideFold : F.pitchTarget.glideOpen;
      drag = folded ? F.drag.folded : F.drag.open;
    }
    if (this.pos.y > F.ceiling && target > 0) target = 0;           // 高すぎるところでは上昇をやめる
    target += steer.pitch * F.pitchInput;
    this.pitch += (target - this.pitch) * (1 - Math.exp(-F.pitchRate * dt));
    this.pitch = clamp(this.pitch, -1.25, 1.1);

    // 速さ: 羽ばたきの加速 − 空気抵抗 − 上向きに進むときの重力(下向きなら加速)
    this.speed += this.pendingKick; this.pendingKick = 0;
    this.speed += (-F.g * Math.sin(this.pitch) - drag * this.speed) * dt;
    this.speed = clamp(this.speed, 2, F.vMax);

    // 旋回(遅いほど小回り)
    const rate = steer.turn * F.turnRate * clamp(12 / this.speed, 0.55, 1.3);
    this.yawRate += (rate - this.yawRate) * (1 - Math.exp(-8 * dt));
    this.yaw += this.yawRate * dt;
    this.roll += (this.yawRate * F.bankPerTurn - this.roll) * (1 - Math.exp(-6 * dt));

    this.pos.addScaledVector(this.forward(), this.speed * dt);
    if (this.pos.y < F.groundClear) { this.pos.y = F.groundClear; this.pitch = Math.max(this.pitch, 0); this.speed *= 1 - 0.8 * dt; }

    // 翼の姿勢
    let s = this.stroke;
    if (s >= 0) { s += dt / this.strokeDur; this.stroke = s > 1 ? -1 : s; }
    const UP = F.wingUp, DOWN = F.wingDown;
    let flap: number;
    if (s < 0 || s > 1) flap = flapping ? UP : -0.15;
    else flap = s < 0.45 ? UP + (DOWN - UP) * ease(s / 0.45) : DOWN + (UP - DOWN) * ease((s - 0.45) / 0.55);
    const foldT = !flapping && this.mode === 'glide' && this.speed > F.vFold ? 1 : 0;
    this.fold += (foldT - this.fold) * (1 - Math.exp(-9 * dt));
    this.tail += ((flapping ? 0.8 : 0.1) - this.tail) * (1 - Math.exp(-6 * dt));
    return {
      flap: flap * (1 - this.fold) + -0.18 * this.fold,
      sweep: 0.12 + 0.95 * this.fold + (this.mode === 'burst' ? 0.1 : 0),
      fold: this.fold, tail: this.tail,
    };
  }
}

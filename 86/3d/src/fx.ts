import * as THREE from 'three';
import { FX, FLIGHT } from './defs';
import type { Flight } from './flight';

// 速さの演出: 流線(カメラの周りを後ろへ流れる筋)・ふち暗・いいリズムの輪・コンボ表示
const css = `
#vig{position:fixed;inset:0;pointer-events:none;opacity:0;background:radial-gradient(ellipse at center,transparent 52%,#0b1a33 130%);z-index:1}
#flash{position:fixed;inset:0;pointer-events:none;opacity:0;background:radial-gradient(ellipse at center,transparent 30%,#fff 120%);z-index:1}
#combo{position:fixed;left:50%;bottom:22%;transform:translateX(-50%);pointer-events:none;font:700 30px -apple-system,"Hiragino Sans",sans-serif;color:#fff;text-shadow:0 2px 10px #0a2a5a99,0 0 3px #0a2a5a;opacity:0;z-index:2;letter-spacing:.06em}
#combo.pop{animation:cp .5s ease-out}
@keyframes cp{0%{transform:translateX(-50%) scale(1.5);opacity:1}100%{transform:translateX(-50%) scale(1);opacity:0}}`;

export function createFx(scene: THREE.Scene, camera: THREE.Camera) {
  document.head.insertAdjacentHTML('beforeend', `<style>${css}</style>`);
  document.body.insertAdjacentHTML('beforeend', '<div id="vig"></div><div id="flash"></div><div id="combo"></div>');
  const vig = document.getElementById('vig')!, flash = document.getElementById('flash')!, comboEl = document.getElementById('combo')!;

  // 流線: カメラの前の筒の中に、奥から手前へ流れる細い板。長さは速さに比例
  const N = FX.lines;
  const pos = new Float32Array(N * 4 * 3), col = new Float32Array(N * 4 * 4), idx: number[] = [];
  type Streak = { a: number; r: number; d: number };
  const seed: Streak[] = Array.from({ length: N }, () => ({ a: 0, r: 0, d: 0 }));
  const respawn = (s: Streak, anywhere: boolean) => { s.a = Math.random() * 6.283; s.r = 1.6 + Math.random() * 6; s.d = anywhere ? 6 + Math.random() * 44 : 40 + Math.random() * 14; };
  seed.forEach((s) => respawn(s, true));
  for (let i = 0; i < N; i++) idx.push(i * 4, i * 4 + 1, i * 4 + 2, i * 4 + 2, i * 4 + 1, i * 4 + 3);
  const geo = new THREE.BufferGeometry();
  geo.setAttribute('position', new THREE.BufferAttribute(pos, 3));
  geo.setAttribute('color', new THREE.BufferAttribute(col, 4));
  geo.setIndex(idx);
  const mat = new THREE.MeshBasicMaterial({ vertexColors: true, transparent: true, depthWrite: false, fog: false, side: THREE.DoubleSide });
  const lines = new THREE.Mesh(geo, mat);
  lines.frustumCulled = false; lines.renderOrder = 10;
  camera.add(lines); scene.add(camera);

  // 輪: いいリズム・弾丸の加速のとき、鳥の位置に出て、その場に残って広がりながら消える
  const rings: { m: THREE.Mesh; t: number; size: number }[] = [];
  const ringGeo = new THREE.RingGeometry(0.93, 1, 40);
  const fwd = new THREE.Vector3(), q = new THREE.Quaternion(), Z = new THREE.Vector3(0, 0, 1);
  function ring(f: Flight, color: string, size: number) {
    const m = new THREE.Mesh(ringGeo, new THREE.MeshBasicMaterial({ color, transparent: true, depthWrite: false, fog: false, side: THREE.DoubleSide, blending: THREE.AdditiveBlending }));
    m.position.copy(f.pos); f.forward(fwd); m.quaternion.copy(q.setFromUnitVectors(Z, fwd));
    scene.add(m); rings.push({ m, t: 0, size });
  }
  let flashV = 0, punch = 0;
  return {
    /** 流線とふち暗を速さに合わせて動かす。camera.ts が使う punch(加速の瞬間の広がり)を返す */
    update(f: Flight, dt: number) {
      const k = Math.max(0, Math.min(1, f.speed / FLIGHT.vMax));
      const kk = Math.max(0, (k - FX.lineFrom) / (1 - FX.lineFrom));
      mat.opacity = Math.min(1, kk * 1.6);
      const len = Math.max(0.6, f.speed * FX.lineLen);
      for (let i = 0; i < N; i++) {
        const s = seed[i];
        s.d -= f.speed * FX.lineSpeed * dt; // カメラの前方 d(m)から手前へ流れる
        if (s.d < 0.5) respawn(s, false);
        const x = Math.cos(s.a) * s.r, y = Math.sin(s.a) * s.r * 0.75;
        const hw = 0.035; // 板の半幅(m)。筒の接線の向きに広げる(真正面から見ても細く見える)
        const tx = -Math.sin(s.a) * hw, ty = Math.cos(s.a) * hw;
        const z0 = -s.d, z1 = -(s.d + len), o = i * 12;
        pos.set([x - tx, y - ty, z0, x + tx, y + ty, z0, x - tx, y - ty, z1, x + tx, y + ty, z1], o);
        const a = 0.55 * Math.min(1, s.d / 8);
        col.set([1, 1, 1, a, 1, 1, 1, a, 1, 1, 1, 0, 1, 1, 1, 0], i * 16);
      }
      geo.attributes.position.needsUpdate = true; geo.attributes.color.needsUpdate = true;
      vig.style.opacity = String(kk * FX.vignette);
      flashV = Math.max(0, flashV - dt * 2.2); flash.style.opacity = String(flashV);
      punch = Math.max(0, punch - dt * 2.4);
      for (let i = rings.length - 1; i >= 0; i--) {
        const r = rings[i]; r.t += dt / FX.ringLife;
        if (r.t >= 1) { scene.remove(r.m); (r.m.material as THREE.Material).dispose(); rings.splice(i, 1); continue; }
        r.m.scale.setScalar(0.6 + r.size * (1 - (1 - r.t) ** 2));
        (r.m.material as THREE.MeshBasicMaterial).opacity = (1 - r.t) * 0.9;
      }
      return { punch, k };
    },
    good(f: Flight, combo: number) {
      ring(f, combo >= 5 ? '#ffe27a' : '#9fe6ff', FX.ringSize * (0.5 + 0.1 * Math.min(combo, 8)));
      comboEl.textContent = `いいリズム ×${combo}`;
      comboEl.classList.remove('pop'); void comboEl.offsetWidth; comboEl.classList.add('pop');
    },
    miss() { comboEl.classList.remove('pop'); },
    launch(f: Flight, power: number) {
      ring(f, '#ffffff', FX.ringSize * (1.4 + power)); ring(f, '#ffd36b', FX.ringSize * (0.9 + power));
      flashV = 0.35 + 0.35 * power; punch = 1;
      comboEl.textContent = 'ヒューン!'; comboEl.classList.remove('pop'); void comboEl.offsetWidth; comboEl.classList.add('pop');
    },
  };
}

import * as THREE from 'three';
import { CAMERA as C, FLIGHT } from './defs';
import type { Flight } from './flight';

/** 鳥の後ろ上から追う。速いほど遠く・広角に */
export function createChase(camera: THREE.PerspectiveCamera) {
  const back = new THREE.Vector3(), want = new THREE.Vector3(), look = new THREE.Vector3(), fwd = new THREE.Vector3();
  let first = true;
  const follow = (f: Flight, dt: number, punch = 0, t = 0) => {
    const k = Math.min(1, f.speed / FLIGHT.vMax);
    f.forward(fwd);
    // 進む向きの水平成分 + 上下角を半分だけ反映(急降下でも真後ろに回り込みすぎない)
    back.set(fwd.x, fwd.y * 0.5, fwd.z).normalize().multiplyScalar(-(C.distMin + (C.distMax - C.distMin) * k));
    want.copy(f.pos).add(back); want.y += C.height;
    want.y = Math.max(want.y, 1.5);
    if (first) { camera.position.copy(want); first = false; }
    camera.position.lerp(want, 1 - Math.exp(-(C.follow + (C.followFast - C.follow) * k) * dt));
    const sh = C.shake * Math.max(0, k - 0.5) * 2;
    if (sh > 0) camera.position.add(back.set((Math.random() - 0.5) * sh, (Math.random() - 0.5) * sh, (Math.random() - 0.5) * sh)); // 高速の震え
    look.copy(f.pos).addScaledVector(fwd, 3.5);
    camera.lookAt(look);
    const kf = Math.max(0, (f.speed - C.fovFrom) / (FLIGHT.vMax - C.fovFrom));
    const fov = C.fovMin + (C.fovMax - C.fovMin) * kf + C.punchFov * punch;
    camera.fov += (fov - camera.fov) * (1 - Math.exp(-(punch > 0 ? 10 : 3) * dt));
    camera.updateProjectionMatrix();
  };
  /** やり直しなどで鳥が飛んだとき、カメラも一気に追いつかせる */
  follow.snap = () => { first = true; };
  return follow;
}

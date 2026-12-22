import * as THREE from 'three';
import { CAMERA } from './defs';
import { createWorld } from './world';
import { createCity } from './city';
import { createBird } from './bird';
import { Flight } from './flight';
import { createInput } from './input';
import { createChase } from './camera';
import { createHud } from './hud';
import { createFx } from './fx';
import { createAudio } from './audio';

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.setSize(innerWidth, innerHeight);
document.body.appendChild(renderer.domElement);

const world = createWorld();
const camera = new THREE.PerspectiveCamera(CAMERA.fovMin, innerWidth / innerHeight, CAMERA.near, CAMERA.far);
const city = createCity(camera, renderer);
world.scene.add(city.tiles.group);
const bird = createBird();
world.scene.add(bird.root);

const flight = new Flight();
const fx = createFx(world.scene, camera);
const audio = createAudio();
flight.onEvent = (e) => {
  if (e.type === 'flap') audio.flap();
  else if (e.type === 'good') { fx.good(flight, e.combo); audio.good(e.combo); }
  else if (e.type === 'miss') fx.miss();
  else if (e.type === 'launch') { fx.launch(flight, e.power); audio.launch(e.power); }
};
const chase = createChase(camera);
let simTime = 0, paused = false;
const reset = () => { flight.reset(); chase.snap(); };
const pause = (on: boolean) => {
  paused = on; hud.pause(on);
  (window as any).__devkit?.showMemo?.(on); // 開発モードのメモ欄はポーズ中だけ出す
};
// 開発モードのメモ欄は、serve.py が差し込むと最初から出ているので、ゲーム中は隠す(ポーズで出る)
addEventListener('load', () => setTimeout(() => (window as any).__devkit?.showMemo?.(false), 0));
const input = createInput({
  onTap: () => { audio.start(); if (!paused) flight.tap(simTime); },
  onLook: () => world.nextLook(),
  onReset: () => reset(),
  onPause: () => pause(!paused),
});
const hud = createHud(() => world.nextLook(), () => pause(false));

addEventListener('resize', () => {
  camera.aspect = innerWidth / innerHeight; camera.updateProjectionMatrix();
  renderer.setSize(innerWidth, innerHeight);
  city.tiles.setResolutionFromRenderer(camera, renderer);
});

let last = performance.now();
renderer.setAnimationLoop((t) => {
  const dt = Math.min(0.05, (t - last) / 1000); last = t;
  if (!paused) {
    simTime += dt;
    const pose = flight.update(dt, simTime, input.steer());
    bird.setPose(pose);
    bird.root.position.copy(flight.pos);
    bird.root.rotation.set(0, 0, 0);
    // 向き: yaw(Y) → pitch(X) → roll(Z)。羽ばたいている間は頭を少し起こす
    bird.root.rotation.order = 'YXZ';
    bird.root.rotation.set(flight.pitch + (1 - pose.fold) * 0.22, flight.yaw, flight.roll);
    const f = fx.update(flight, dt);
    audio.wind(f.k);
    chase(flight, dt, f.punch);
  }
  world.follow(camera.position);
  camera.updateMatrixWorld();
  city.setCenter(flight.pos);
  city.tiles.update();
  renderer.render(world.scene, camera);
  const l = world.look;
  hud.update(flight.mode, flight.speed, flight.pos.y, l.id, l.label, city.loadedPercent);
  Object.assign(window, { __game: { flight, camera, world, city, bird, time: () => simTime, reset } }); // 調査・確認用
});

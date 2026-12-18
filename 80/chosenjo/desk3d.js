/* 机の上の3D版。予告状(紙)が机に置いてあり、クリックで手に取って読む。
   紙の絵は Snap.canvas(note) で作る。雰囲気の数値は desk_defs.js、小道具は desk_props.js */
import * as THREE from 'three';
import { PAPER, PRESETS, DEFAULT_PRESET, HOLD, LAMP_ON_SEC, LIFT_DELAY } from './desk_defs.js';
import { woodTexture, windowGobo, makeProps, makeRoom } from './desk_props.js';

const stage = document.getElementById('stage'), ui = document.getElementById('ui'), msg = document.getElementById('msg');
const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(devicePixelRatio, 2));
renderer.shadowMap.enabled = true; renderer.shadowMap.type = THREE.PCFSoftShadowMap;
renderer.outputColorSpace = THREE.SRGBColorSpace;
stage.appendChild(renderer.domElement);
const scene = new THREE.Scene(), camera = new THREE.PerspectiveCamera(38, 1, .1, 60);
const rig = new THREE.Group(); scene.add(rig); // 雰囲気ごとに作り直す部分(光・机・小道具)

/* ---- note の取得: ?id= → API、無ければ localStorage、無ければ見本 ---- */
async function loadNote() {
  const id = new URLSearchParams(location.search).get('id');
  if (id) {
    try { const r = await fetch(P.API + 'notes/' + encodeURIComponent(id)); if (r.ok) { const j = await r.json(); return j.note || j; } } catch (e) {}
  }
  try { const n = JSON.parse(localStorage.getItem('chosenjo.note.v1')); if (n && n.pieces && n.pieces.length) return n; } catch (e) {}
  return View.SAMPLE;
}

/* ---- 紙(表は絵、裏は白。少し反らせる) ---- */
const paper = new THREE.Group(); scene.add(paper);
let sil = null;                                   // 暗いあいだ手紙に被せるシルエット
const dim = { ...PAPER }; // 紙の寸法(台紙Aは白紙部分だけ切り出すので縦横比が変わる)
/* 台紙Aの暗い机の縁を落として、白紙部分だけにする(傾き分の余白を内側に取る) */
function cropPaper(cv, note) {
  const pp = P.TEMPLATES[note.tpl || 'A'].paper; if (!pp) return cv;
  const x0 = (pp.inset[1] + 1.2) / 100 * cv.width, y0 = (pp.inset[0] + 1.8) / 100 * cv.height;
  const w = cv.width - 2 * x0, h = cv.height - 2 * y0, out = document.createElement('canvas');
  out.width = Math.round(w); out.height = Math.round(h); out.getContext('2d').drawImage(cv, x0, y0, w, h, 0, 0, out.width, out.height);
  dim.h = dim.w * out.height / out.width; return out;
}
function buildPaper(tex) {
  const geo = new THREE.PlaneGeometry(dim.w, dim.h, 28, 18), p = geo.attributes.position;
  for (let i = 0; i < p.count; i++) {
    const u = p.getX(i) / (dim.w / 2), v = p.getY(i) / (dim.h / 2);
    p.setZ(i, .05 * u * u * (v > 0 ? 1 : .6) + .02 * (Math.sin(u * 2.4 + v) + 1) + .03 * Math.max(0, v - .4) * (v - .4));
  }
  geo.computeVertexNormals();
  const front = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ map: tex, roughness: .85 }));
  const back = new THREE.Mesh(geo, new THREE.MeshStandardMaterial({ color: '#ece5d6', roughness: .95, side: THREE.BackSide }));
  for (const m of [front, back]) { m.castShadow = true; paper.add(m); }
  // ランプがつく前は、中身が見えないよう手紙の形の黒い影(シルエット)を被せる。つくにつれて透けていく
  sil = new THREE.Mesh(geo, new THREE.MeshBasicMaterial({ color: '#202840', transparent: true, depthWrite: false, polygonOffset: true, polygonOffsetFactor: -2, polygonOffsetUnits: -2 }));
  sil.renderOrder = 1; sil.visible = !!(preset && preset.dark) && lamp.t < 1; paper.add(sil); // 反りの自己影が黒いしみになるので、紙は影を受けない(机への影は落ちる)
}

/* ---- 雰囲気の組み立て ---- */
let preset = null, presetKey = null, holdLight = null;
const lamp = { t: 1, goal: 1, lift: 0 };    // t: 0=消えている 1=ついた。lift: 手に取り始める時刻(ms)
let keyL = null, fillL = null, ambL = null, moonL = null, bulbMat = null;
const hintEl = document.getElementById('lamphint');
function applyPreset(key) {
  presetKey = key; preset = PRESETS[key];
  rig.traverse(o => { if (o.material) { (o.material.map) && o.material.map.dispose(); o.material.dispose(); } o.geometry && o.geometry.dispose(); });
  rig.clear();
  scene.background = new THREE.Color(preset.bg); scene.fog = new THREE.Fog(...preset.fog);
  renderer.toneMapping = THREE.ACESFilmicToneMapping; renderer.toneMappingExposure = preset.exposure;
  const rm = preset.room, desk = new THREE.Mesh(new THREE.PlaneGeometry(16, rm ? rm.deskDepth : 10), new THREE.MeshStandardMaterial({ map: woodTexture(THREE, preset.wood), roughness: .72 }));
  desk.rotation.x = -Math.PI / 2; desk.receiveShadow = true; if (rm) desk.position.z = rm.wallZ + rm.deskDepth / 2; rig.add(desk);
  if (rm) rig.add(makeRoom(THREE, rm));
  ambL = new THREE.AmbientLight(preset.ambient.color, preset.ambient.i); rig.add(ambL);
  if (preset.hemi) rig.add(new THREE.HemisphereLight(preset.hemi.sky, preset.hemi.ground, preset.hemi.i));
  const k = preset.key; let key_;
  if (k.kind === 'spot') {
    key_ = new THREE.SpotLight(k.color, k.i, 0, k.angle, k.penumbra, 1.2);
    if (k.gobo) key_.map = windowGobo(THREE);
    key_.target.position.set(...k.look); rig.add(key_.target);
  } else { key_ = new THREE.DirectionalLight(k.color, k.i); key_.target.position.set(...k.look); rig.add(key_.target); }
  key_.position.set(...k.pos); key_.castShadow = true; key_.shadow.mapSize.set(2048, 2048); key_.shadow.bias = -.0004; key_.shadow.normalBias = .02;
  if (key_.shadow.camera.left !== undefined) Object.assign(key_.shadow.camera, { left: -4, right: 4, top: 4, bottom: -4, near: .5, far: 14 });
  rig.add(key_); keyL = key_; fillL = moonL = null;
  if (preset.fill) {
    const f = preset.fill, l = f.dir ? new THREE.DirectionalLight(f.color, f.i) : new THREE.PointLight(f.color, f.i, f.dist, 1.5);
    l.position.set(...f.pos); rig.add(l); fillL = l;
  }
  if (preset.dark) {   // 月明かり: 窓の格子が机に落ちる(影つきのスポット)
    const m = preset.dark.moon; moonL = new THREE.SpotLight(m.color, 0, 0, m.angle, m.penumbra, 1.2); moonL.map = windowGobo(THREE);
    moonL.position.set(...m.pos); moonL.target.position.set(...m.look); rig.add(moonL.target);
    moonL.castShadow = true; moonL.shadow.mapSize.set(1024, 1024); moonL.shadow.bias = -.0004; moonL.shadow.normalBias = .02; rig.add(moonL);
  }
  holdLight = null;
  if (preset.holdLight) { const h = preset.holdLight; holdLight = new THREE.PointLight(h.color, 0, h.dist, 1.5); holdLight.position.set(...h.pos); rig.add(holdLight); }
  for (const p of makeProps(THREE, preset.props)) rig.add(p);
  bulbMat = null; rig.traverse(o => { if (o.name === 'bulb') bulbMat = o.material; });
  lamp.t = lamp.goal = preset.dark && !startLit ? 0 : 1; lamp.lift = 0;
  if (preset.dark && !startLit) hold.goal = hold.t = 0;
  if (hintEl) { hintEl.textContent = preset.dark ? preset.dark.hint : ''; hintEl.classList.toggle('off', lamp.t >= 1); }
  document.body.classList.toggle('dark', lamp.t < 1);
  camera.fov = preset.cam.fov; hold.t = hold.t || 0; layout();
}

/* ---- 手に取る/戻すの状態と見回し ---- */
let startLit = false;                     // ?lit や ?hold のときは、ランプをつけた状態から始める
const hold = { t: 0, goal: 0 };           // 0=机の上 1=手に取った
const look = { yaw: 0, pitch: 0, ty: 0, tp: 0 };
const V = (a) => new THREE.Vector3(...a);
let holdCam = { pos: V([0, 1, 3]), look: V([0, 1, 1]) };
function layout() {
  const w = stage.clientWidth, h = stage.clientHeight; renderer.setSize(w, h, false); camera.aspect = w / h; camera.updateProjectionMatrix();
  const t = Math.tan(THREE.MathUtils.degToRad(camera.fov / 2));
  const dist = Math.max(dim.w * 1.08 / (2 * t * camera.aspect), dim.h * 1.2 / (2 * t)) * HOLD.dist;
  const c = V([0, HOLD.lift, 1.2]); // 紙の中心
  holdCam = { pos: c.clone().add(V([0, 0, dist])), look: c };
}
addEventListener('resize', layout);

const ease = x => x * x * (3 - 2 * x);
/* ランプの明るさ(0〜1)。つくときは少しちらつく */
const lampLevel = t => { const b = ease(Math.min(1, t)); return t < .4 && t > 0 ? b * (Math.sin(t * 120) > -.25 ? 1 : .15) : b; };
function frame(now) {
  const dt = Math.min(.05, (now - (frame.last || now)) / 1000); frame.last = now;
  hold.t += Math.sign(hold.goal - hold.t) * Math.min(Math.abs(hold.goal - hold.t), dt / 1.0);
  const e = ease(hold.t), pose = preset.paperPose, far = preset.cam.far;
  look.yaw += (look.ty - look.yaw) * .12; look.pitch += (look.tp - look.pitch) * .12;
  // 紙: 机の上の姿勢 → 手前に持ち上げて正面へ(途中で少し弧を描く)
  const bob = hold.t > .99 ? Math.sin(now / 900) * .012 : 0;
  paper.position.set(THREE.MathUtils.lerp(pose.x, 0, e), THREE.MathUtils.lerp(.035, HOLD.lift, e) + Math.sin(Math.PI * e) * .25 + bob, THREE.MathUtils.lerp(pose.z, 1.2, e));
  paper.rotation.set(THREE.MathUtils.lerp(-Math.PI / 2, HOLD.tilt, e), 0, THREE.MathUtils.lerp(pose.yaw, 0, e), 'YXZ');
  const lk = V(far.look).lerp(holdCam.look, e), cp = V(far.pos).lerp(holdCam.pos, e).sub(lk);
  cp.applyAxisAngle(V([0, 1, 0]), look.yaw); cp.applyAxisAngle(V([1, 0, 0]), look.pitch);
  camera.position.copy(lk).add(cp); camera.lookAt(lk);
  lamp.t += Math.sign(lamp.goal - lamp.t) * Math.min(Math.abs(lamp.goal - lamp.t), dt / LAMP_ON_SEC);
  if (lamp.lift && now >= lamp.lift) { lamp.lift = 0; hold.goal = 1; }
  const L = lampLevel(lamp.t);
  if (sil) { sil.visible = L < 1 && !!preset.dark; sil.material.opacity = 1 - L; }
  if (holdLight) holdLight.intensity = preset.holdLight.i * e * L;
  if (preset.dark) {
    const d = preset.dark;
    keyL.intensity = preset.key.i * L; if (fillL) fillL.intensity = preset.fill.i * L;
    ambL.intensity = THREE.MathUtils.lerp(d.ambient, preset.ambient.i, L); moonL.intensity = d.moon.i * (1 - L * .8);
    if (d.ambientColor) ambL.color.set(d.ambientColor).lerp(new THREE.Color(preset.ambient.color), L);
    if (bulbMat) bulbMat.color.set(d.bulbOff).lerp(new THREE.Color('#ffe2ae'), L);
  }
  renderer.render(scene, camera); requestAnimationFrame(frame);
}

/* クリック(ほとんど動かさない)で手に取る/戻す。ドラッグは見回し */
let down = null;
stage.addEventListener('pointerdown', ev => { down = { x: ev.clientX, y: ev.clientY, moved: false }; stage.setPointerCapture(ev.pointerId); });
stage.addEventListener('pointermove', ev => {
  if (!down) return; const dx = ev.clientX - down.x, dy = ev.clientY - down.y;
  if (Math.hypot(dx, dy) > 5) down.moved = true;
  if (down.moved) { const m = HOLD.look; look.ty = THREE.MathUtils.clamp(-dx / stage.clientWidth * 1.2, -m, m); look.tp = THREE.MathUtils.clamp(-dy / stage.clientHeight * .8, -m / 2, m / 2); }
});
const ray = new THREE.Raycaster();
function onPaper(ev) {   // クリックが手紙の上か(消えている間は手紙の位置が目印)
  const r = stage.getBoundingClientRect();
  ray.setFromCamera(new THREE.Vector2((ev.clientX - r.left) / r.width * 2 - 1, -((ev.clientY - r.top) / r.height * 2 - 1)), camera);
  return ray.intersectObjects(paper.children, false).length > 0;
}
stage.addEventListener('pointerup', ev => {
  if (down && !down.moved) {
    if (preset.dark && lamp.goal < 1) { if (onPaper(ev)) { lamp.goal = 1; lamp.lift = performance.now() + LIFT_DELAY * 1000; hintEl && hintEl.classList.add('off'); document.body.classList.remove('dark'); } }  // 1回目: ランプをつけて、つき終わるころに手に取る
    else if (lamp.t >= 1 || !preset.dark) hold.goal = hold.goal ? 0 : 1;                                                                                              // 2回目以降: 手に取る/戻す
  }
  down = null; look.ty = look.tp = 0;
});

/* 切り替えボタン */
for (const [k, p] of Object.entries(PRESETS)) {
  const b = document.createElement('button'); b.textContent = p.name; b.dataset.k = k;
  b.onclick = () => { applyPreset(k); mark(); }; ui.appendChild(b);
}
const mark = () => ui.querySelectorAll('button').forEach(b => b.classList.toggle('on', b.dataset.k === presetKey));

(async () => {
  const q = new URLSearchParams(location.search);
  startLit = q.has('lit') || q.has('hold');
  applyPreset(PRESETS[q.get('look')] ? q.get('look') : DEFAULT_PRESET); mark();
  startLit = false;
  if (q.has('hold')) { hold.goal = hold.t = 1; }
  requestAnimationFrame(frame);
  try {
    const note = await loadNote(), cv = cropPaper(await Snap.canvas(note, 2000), note);
    const tex = new THREE.CanvasTexture(cv); tex.colorSpace = THREE.SRGBColorSpace; tex.anisotropy = renderer.capabilities.getMaxAnisotropy();
    buildPaper(tex); layout(); msg.remove(); document.body.dataset.ready = '1';  // 読み込み完了(ローディング表示を消し、案内を出す)
  } catch (e) { msg.classList.add('err'); msg.textContent = '紙を作れませんでした: ' + e.message; }
})();

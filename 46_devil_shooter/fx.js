// fx.js — 光と粒の道具。パーティクルの使い回し・衝撃の輪・閃光・点光源・画面の揺れ・ヒットストップ。
window.FX = (() => {
  const V = (x, y, z) => new BABYLON.Vector3(x, y, z);
  const C4 = (hex, a = 1) => { const c = BABYLON.Color3.FromHexString(hex); return new BABYLON.Color4(c.r, c.g, c.b, a); };
  let scene, tex, light, shake = 0, slow = 0;
  const pools = {}, rings = [], flashes = [];

  function dotTexture() {
    const t = new BABYLON.DynamicTexture("dot", { width: 64, height: 64 }, scene, false);
    const ctx = t.getContext(), g = ctx.createRadialGradient(32, 32, 0, 32, 32, 32);
    g.addColorStop(0, "rgba(255,255,255,1)"); g.addColorStop(0.25, "rgba(255,255,255,0.85)"); g.addColorStop(1, "rgba(255,255,255,0)");
    ctx.fillStyle = g; ctx.fillRect(0, 0, 64, 64); t.hasAlpha = true; t.update();
    return t;
  }

  // 寿命は秒、power は m/s、gravity は m/s²(updateSpeed=1/60 で秒単位になる)
  function makePS(name, cap, o) {
    const ps = new BABYLON.ParticleSystem(name, cap, scene);
    ps.particleTexture = tex; ps.blendMode = BABYLON.ParticleSystem.BLENDMODE_ADD;
    ps.emitter = V(0, -100, 0); ps.createSphereEmitter(o.emitR || 0.1, 1);
    [ps.minSize, ps.maxSize] = o.size; [ps.minLifeTime, ps.maxLifeTime] = o.life; [ps.minEmitPower, ps.maxEmitPower] = o.power;
    ps.gravity = V(0, o.gravity || 0, 0); ps.updateSpeed = 1 / 60; ps.emitRate = o.rate || 0;
    ps.colorDead = new BABYLON.Color4(0, 0, 0, 0);
    if (o.stretch) ps.billboardMode = BABYLON.ParticleSystem.BILLBOARDMODE_STRETCHED;
    const e = o.endSize ?? 0.1;   // 大きさの変化は「実寸」で指定する(倍率ではない)
    ps.addSizeGradient(0, o.size[0], o.size[1]); ps.addSizeGradient(1, o.size[0] * e, o.size[1] * e);
    if (o.drag) ps.addDragGradient(0, o.drag);
    ps.start();
    return ps;
  }

  const KINDS = {
    spark: { n: 14, cap: 300, size: [0.05, 0.12], life: [0.2, 0.5], power: [5, 14], gravity: -9, stretch: true, drag: 0.08 },
    ember: { n: 10, cap: 400, size: [0.15, 0.45], life: [0.4, 1.0], power: [1, 5], gravity: 1.5, drag: 0.05, emitR: 0.3 },
    blob:  { n: 6, cap: 300, size: [0.6, 1.6], life: [0.25, 0.6], power: [2, 7], endSize: 0, drag: 0.1, emitR: 0.4 },
  };

  function init(sc) {
    scene = sc; tex = dotTexture();
    for (const k in KINDS) pools[k] = { i: 0, list: Array.from({ length: KINDS[k].n }, (_, j) => makePS(k + j, KINDS[k].cap, KINDS[k])) };
    for (let i = 0; i < 14; i++) {
      const r = BABYLON.MeshBuilder.CreateTorus("ring" + i, { diameter: 1, thickness: 0.05, tessellation: 48 }, scene);
      r.rotation.x = Math.PI / 2; r.bakeCurrentTransformIntoVertices();
      r.billboardMode = BABYLON.Mesh.BILLBOARDMODE_ALL; r.setEnabled(false);
      r.material = glowMat("ringm" + i, "#ffffff"); rings.push({ m: r, t: 1, life: 1, s0: 0, s1: 1 });
      const f = BABYLON.MeshBuilder.CreateSphere("flash" + i, { diameter: 1, segments: 12 }, scene);
      f.setEnabled(false); f.material = glowMat("flm" + i, "#ffffff"); flashes.push({ m: f, t: 1, life: 1, s0: 0, s1: 1 });
    }
    light = new BABYLON.PointLight("fxlight", V(0, -50, 0), scene); light.intensity = 0; light.range = 18;
  }

  function glowMat(name, hex) {
    const m = new BABYLON.StandardMaterial(name, scene);
    m.diffuseColor = BABYLON.Color3.Black(); m.specularColor = BABYLON.Color3.Black(); m.disableLighting = true;
    m.emissiveColor = BABYLON.Color3.FromHexString(hex); m.backFaceCulling = false;
    return m;
  }

  function burst(kind, pos, n, hex1, hex2) {
    const p = pools[kind], ps = p.list[p.i]; p.i = (p.i + 1) % p.list.length;
    ps.emitter = pos.clone(); ps.color1 = C4(hex1); ps.color2 = C4(hex2 || hex1); ps.manualEmitCount = n;
  }
  function start(list, pos, hex, s0, s1, life) {
    const it = list.reduce((a, b) => (b.t >= 1 ? b : a.t >= 1 ? a : a.t > b.t ? a : b));
    it.m.position.copyFrom(pos); it.m.material.emissiveColor = BABYLON.Color3.FromHexString(hex);
    Object.assign(it, { t: 0, life, s0, s1 }); it.m.setEnabled(true);
  }
  const ring = (pos, hex, size, life = 0.4) => start(rings, pos, hex, size * 0.15, size, life);
  const flash = (pos, hex, size, life = 0.15) => start(flashes, pos, hex, size, size * 0.3, life);
  function lightFlash(pos, hex, k) { light.position.copyFrom(pos); light.diffuse = BABYLON.Color3.FromHexString(hex); light.intensity = Math.max(light.intensity, k); }
  const addShake = (k) => (shake = Math.max(shake, k));
  const hitstop = (s) => (slow = Math.max(slow, s));

  // 実時間 dt で呼ぶ。ゲーム側に渡す時間の倍率を返す
  function update(dt) {
    for (const list of [rings, flashes]) for (const it of list) {
      if (it.t >= 1) continue;
      it.t = Math.min(1, it.t + dt / it.life);
      const e = 1 - (1 - it.t) ** 3, s = it.s0 + (it.s1 - it.s0) * e;
      it.m.scaling.setAll(s); it.m.visibility = 1 - it.t;
      if (it.t >= 1) it.m.setEnabled(false);
    }
    light.intensity *= Math.exp(-dt * 9);
    shake *= Math.exp(-dt * 10);
    slow = Math.max(0, slow - dt);
    return slow > 0 ? 0.12 : 1;
  }
  const shakeOffset = () => V((Math.random() - 0.5) * shake, (Math.random() - 0.5) * shake, (Math.random() - 0.5) * shake);

  // 連続で出す粒(必殺技の尾・周りの漂う粒)
  function stream(name, o) { return makePS(name, o.cap || 600, o); }

  return { init, burst, ring, flash, lightFlash, addShake, hitstop, update, shakeOffset, stream, glowMat, C4 };
})();

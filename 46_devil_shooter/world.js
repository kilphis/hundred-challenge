// world.js — 背景: 光る格子の地面・両脇の尖塔・漂う粒・ライト。プレイヤーについて動かす。
window.WORLD = (() => {
  const V = (x, y, z) => new BABYLON.Vector3(x, y, z);
  const C = (h) => BABYLON.Color3.FromHexString(h);
  const rnd = (a, b) => a + Math.random() * (b - a);
  let ground, cell, motes;
  const pillars = [], SPAN = 180;

  function init(scene) {
    const W = DEFS.WORLD; cell = W.cell;
    scene.clearColor = BABYLON.Color4.FromHexString(W.bg + "ff");
    scene.ambientColor = new BABYLON.Color3(1, 1, 1);
    scene.fogMode = BABYLON.Scene.FOGMODE_EXP2; scene.fogDensity = W.fog; scene.fogColor = C(W.bg);

    const hemi = new BABYLON.HemisphericLight("hemi", V(0.2, 1, -0.4), scene); hemi.intensity = 0.55; hemi.groundColor = C("#30183a");
    const sun = new BABYLON.DirectionalLight("sun", V(0.3, -0.7, 0.6), scene); sun.intensity = 0.5;
    const rim = new BABYLON.DirectionalLight("rim", V(-0.2, -0.3, -1), scene); rim.intensity = 0.6; rim.diffuse = C(DEFS.LOOK.fx);

    // 地面: 1マスぶんの線を描いたテクスチャを敷き詰め、emissive にして線だけ光らせる
    const tex = new BABYLON.DynamicTexture("grid", { width: 256, height: 256 }, scene, true);
    const ctx = tex.getContext();
    ctx.fillStyle = "#000000"; ctx.fillRect(0, 0, 256, 256);
    ctx.strokeStyle = W.grid; ctx.lineWidth = 5; ctx.strokeRect(0, 0, 256, 256);
    ctx.fillStyle = W.grid; ctx.fillRect(124, 124, 8, 8);
    tex.update(); tex.wrapU = tex.wrapV = BABYLON.Texture.WRAP_ADDRESSMODE;
    tex.uScale = tex.vScale = 240 / cell;
    ground = BABYLON.MeshBuilder.CreateGround("ground", { width: 240, height: 240 }, scene);
    const gm = new BABYLON.StandardMaterial("gm", scene);
    gm.diffuseColor = C("#120818"); gm.specularColor = BABYLON.Color3.Black(); gm.emissiveTexture = tex; gm.ambientColor = C("#080410");
    ground.material = gm;

    // 尖塔: 柱+円錐を1つにまとめ、インスタンスで並べる。光る帯は別メッシュ
    const body = BABYLON.Mesh.MergeMeshes([
      BABYLON.MeshBuilder.CreateCylinder("pc", { height: 8, diameterTop: 0.9, diameterBottom: 1.4, tessellation: 6 }, scene),
      (() => { const m = BABYLON.MeshBuilder.CreateCylinder("pt", { height: 4, diameterTop: 0, diameterBottom: 1.1, tessellation: 6 }, scene); m.position.y = 6; return m; })(),
    ], true);
    body.position.y = -100;
    const pm = new BABYLON.StandardMaterial("pm", scene); pm.diffuseColor = C(W.pillarColor); pm.specularColor = C("#402850");
    body.material = pm;
    const band = BABYLON.MeshBuilder.CreateTorus("band", { diameter: 1.35, thickness: 0.1, tessellation: 6 }, scene);
    band.material = FX.glowMat("bandm", W.pillarGlow); band.position.y = -100;
    for (let i = 0; i < 36; i++) {
      const s = i % 2 ? 1 : -1, x = s * rnd(13, 32), z = (i / 36) * SPAN - 20, k = rnd(0.7, 1.6);
      const b = body.createInstance("p" + i), r = band.createInstance("b" + i);
      b.scaling.setAll(k); r.scaling.setAll(k);
      pillars.push({ b, r, x, z, k });
    }

    // 漂う粒(箱の範囲で湧き、ワールドに残るので進むと流れて見える)
    motes = FX.stream("motes", {
      cap: 900, size: [0.04, 0.14], life: [2, 4], power: [0.1, 0.5], gravity: 0.3, rate: 90, endSize: 0.3,
    });
    motes.createBoxEmitter(V(-0.3, 0.5, -0.3), V(0.3, 1, 0.3), V(-16, 0, -4), V(16, 7, 34));
    motes.color1 = FX.C4(DEFS.LOOK.fx, 0.8); motes.color2 = FX.C4(DEFS.LOOK.fx2, 0.6);
  }

  function update(p) {
    ground.position.x = Math.round(p.x / cell) * cell;
    ground.position.z = Math.round(p.z / cell) * cell;
    for (const q of pillars) {
      while (q.z < p.z - 15) q.z += SPAN;
      q.b.position.set(q.x, 4 * q.k - 0.2, q.z);
      q.r.position.set(q.x, 5.6 * q.k, q.z);
    }
    motes.emitter = V(p.x, 0, p.z);
  }

  return { init, update };
})();

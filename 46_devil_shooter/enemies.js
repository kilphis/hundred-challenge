// enemies.js — 敵の出現・動き・被弾・撃破の光。強さ = 最大HP。
window.ENEMIES = (() => {
  const V = (x, y, z) => new BABYLON.Vector3(x, y, z);
  const C = (h) => BABYLON.Color3.FromHexString(h);
  const rnd = (a, b) => a + Math.random() * (b - a);
  let scene, D, nextGiantZ = 18;
  const list = [];

  function init(sc) { scene = sc; D = window.DEFS; }

  function make(type, pos) {
    const t = D.ENEMIES[type], r = t.r;
    const root = new BABYLON.TransformNode("enemy", scene); root.position = pos;
    const shellMat = new BABYLON.StandardMaterial("shell", scene);
    shellMat.diffuseColor = C(t.shell); shellMat.specularColor = new BABYLON.Color3(0.5, 0.4, 0.5); shellMat.specularPower = 24;
    const coreMat = FX.glowMat("core", t.core);
    const spin = [];   // 多面体の size は頂点まで約1.4倍(八面体)・1.9倍(二十面体)。核が面から覗く大きさにする
    const mesh = (m, mat) => { m.parent = root; m.material = mat; return m; };
    const core = mesh(BABYLON.MeshBuilder.CreateSphere("c", { diameter: 1, segments: 16 }, scene), coreMat);
    if (type === "imp") {
      core.scaling.setAll(r * 1.2);
      const s = mesh(BABYLON.MeshBuilder.CreatePolyhedron("p", { type: 1, size: r * 0.5 }, scene), shellMat); spin.push([s, 2.2]);
    } else if (type === "knight") {
      core.scaling.setAll(r * 0.95);
      const s = mesh(BABYLON.MeshBuilder.CreatePolyhedron("p", { type: 1, size: r * 0.45 }, scene), shellMat); s.scaling = V(1, 1.7, 1); spin.push([s, 0.8]);
      const orbit = new BABYLON.TransformNode("o", scene); orbit.parent = root; spin.push([orbit, 2.5]);
      for (let i = 0; i < 3; i++) {
        const a = (i / 3) * Math.PI * 2, sh = BABYLON.MeshBuilder.CreatePolyhedron("sh", { type: 1, size: r * 0.18 }, scene);
        sh.parent = orbit; sh.material = coreMat; sh.position = V(Math.cos(a) * r * 1.2, 0, Math.sin(a) * r * 1.2); sh.scaling.y = 2;
      }
    } else {
      core.scaling.setAll(r * 1.45);
      const s = mesh(BABYLON.MeshBuilder.CreatePolyhedron("p", { type: 3, size: r * 0.45 }, scene), shellMat); spin.push([s, 0.4]);
      for (const [k, tilt] of [[1.0, 0.5], [-0.7, -0.9]]) {
        const ring = mesh(BABYLON.MeshBuilder.CreateTorus("r", { diameter: r * 2.7, thickness: 0.06, tessellation: 64 }, scene), coreMat);
        const holder = new BABYLON.TransformNode("h", scene); holder.parent = root; holder.rotation.x = tilt;
        ring.parent = holder; spin.push([holder, k, "y"]);
      }
    }
    const e = { type, t, root, shellMat, core, spin, hp: t.hp, maxHp: t.hp, r, flash: 0, phase: Math.random() * 7, alive: true, baseY: pos.y, coreBase: core.scaling.x };
    list.push(e);
    return e;
  }

  function spawnAhead(pz) {
    const S = D.SPAWN, total = Object.values(D.ENEMIES).reduce((a, t) => a + (t.weight || 0), 0);
    let w = Math.random() * total, type = "imp";
    for (const k in D.ENEMIES) { w -= D.ENEMIES[k].weight; if (w <= 0) { type = k; break; } }
    make(type, V(rnd(-S.spreadX, S.spreadX), rnd(...S.y), pz + rnd(...S.ahead)));
  }

  function update(dt, time, player) {
    const S = D.SPAWN;
    if (player.z >= nextGiantZ) { make("giant", V(rnd(-4, 4), 3.2, player.z + 42)); nextGiantZ += S.giantEvery; }
    while (list.filter((e) => e.type !== "giant").length < S.active) spawnAhead(player.z);
    for (const e of list) {
      const p = e.root.position;
      p.y = e.baseY + Math.sin(time * 1.6 + e.phase) * 0.35;
      const dx = player.x - p.x, dz = player.z + 6 - p.z, l = Math.hypot(dx, dz) || 1;
      p.x += (dx / l) * e.t.drift * 0.4 * dt + Math.sin(time * 0.7 + e.phase) * e.t.drift * dt;
      if (dz < -2) p.z += (dz / l) * e.t.drift * dt;
      for (const [m, k, ax] of e.spin) m.rotation[ax || "y"] += k * dt;
      e.flash = Math.max(0, e.flash - dt);
      e.shellMat.emissiveColor = e.flash > 0 ? new BABYLON.Color3(1, 1, 1) : BABYLON.Color3.Black();
      e.core.scaling.setAll(e.core.scaling.x + (e.coreBase - e.core.scaling.x) * Math.min(1, dt * 12));
      if (p.z < player.z - S.behind) remove(e);
    }
    for (let i = list.length - 1; i >= 0; i--) if (!list[i].alive) list.splice(i, 1);
  }

  function remove(e) { e.alive = false; e.root.dispose(false, true); }

  // 戻り値: 倒したらその敵の score、それ以外 0
  function damage(e, amount, at, hex) {
    if (!e.alive) return 0;
    e.hp -= amount; e.flash = D.FX.flashTime;
    e.core.scaling.setAll(e.coreBase * 1.18);
    FX.burst("spark", at, D.FX.hitSparks, hex, "#ffffff");
    if (e.hp > 0) return 0;
    const pos = e.root.position.clone(), big = e.type === "giant", F = D.FX;
    FX.burst("spark", pos, big ? F.giantSparks : F.killSparks, e.t.core, "#ffffff");
    FX.burst("ember", pos, big ? 120 : 30, e.t.core, "#b040ff");
    FX.burst("blob", pos, big ? 40 : 10, "#ffffff", e.t.core);
    FX.flash(pos, "#ffffff", e.r * 3, big ? 0.3 : 0.14);
    FX.ring(pos, e.t.core, e.r * 6, big ? 0.7 : 0.35);
    if (e.type !== "imp") FX.ring(pos, "#b040ff", e.r * 9, big ? 1.0 : 0.5);
    FX.lightFlash(pos, e.t.core, big ? 6 : 2.5);
    FX.addShake(big ? F.shake.giant : F.shake.kill);
    if (big) FX.hitstop(F.hitstop.giant);
    remove(e);
    return e.t.score;
  }

  // 光線と球の当たり: 一番手前の敵と距離
  function rayHit(o, d, maxT) {
    let best = null, bt = maxT;
    for (const e of list) {
      if (!e.alive) continue;
      const oc = o.subtract(e.root.position), b = BABYLON.Vector3.Dot(oc, d), c = oc.lengthSquared() - e.r * e.r, h = b * b - c;
      if (h < 0) continue;
      const t = -b - Math.sqrt(h);
      if (t > 0 && t < bt) { bt = t; best = e; }
    }
    return { e: best, t: bt };
  }

  function strongest(pos, range) {
    let best = null;
    for (const e of list) {
      if (!e.alive) continue;
      const d = BABYLON.Vector3.Distance(pos, e.root.position);
      if (d > range) continue;
      if (!best || e.maxHp > best.e.maxHp || (e.maxHp === best.e.maxHp && d < best.d)) best = { e, d };
    }
    return best && best.e;
  }

  return { init, update, damage, rayHit, strongest, list };
})();

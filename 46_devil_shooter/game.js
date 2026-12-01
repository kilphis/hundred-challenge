// game.js — 操作・カメラ・弾幕・必殺技・注目(ロックオン)・HUD。数値は defs.js。
(() => {
  const D = DEFS, P = D.PLAYER, CM = D.CAMERA, LK = D.LOCK, SP = D.SPECIAL, LOOK = D.LOOK;
  const V = (x, y, z) => new BABYLON.Vector3(x, y, z);
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  const wrapPI = (a) => Math.atan2(Math.sin(a), Math.cos(a));
  const DEMO = new URLSearchParams(location.search).has("demo");
  const $ = (id) => document.getElementById(id);

  const canvas = $("c");
  const engine = new BABYLON.Engine(canvas, true, { preserveDrawingBuffer: true });
  const scene = new BABYLON.Scene(engine);
  const cam = new BABYLON.UniversalCamera("cam", V(0, 2, -4), scene);
  cam.fov = CM.fov; cam.minZ = 0.05; cam.maxZ = 220; cam.inputs.clear();
  FX.init(scene); WORLD.init(scene); ENEMIES.init(scene);
  const glow = new BABYLON.GlowLayer("glow", scene, { blurKernelSize: 64 }); glow.intensity = 1.05;

  const girl = GIRL.build(scene, LOOK);
  const muzzleGlow = BABYLON.MeshBuilder.CreateSphere("mz", { diameter: 1, segments: 10 }, scene);
  muzzleGlow.material = FX.glowMat("mzm", LOOK.fx2);

  // --- 状態 ---
  const S = {
    pos: V(0, P.hover, 0), yaw: 0, pitch: 0.12, time: 0, fireT: 0, cd: 0, score: 0, kills: 0,
    lock: null, lockAng: 0, lockDist: 8, strafe: 0, started: DEMO, paused: false,
  };
  const keys = {};

  // --- 弾幕: 本体とその後ろの尾をインスタンスで使い回す ---
  const coreBase = BABYLON.MeshBuilder.CreateSphere("bc", { diameter: 1, segments: 8 }, scene);
  coreBase.material = FX.glowMat("bcm", "#e890ff"); coreBase.position.y = -100;
  const tailBase = BABYLON.MeshBuilder.CreateSphere("bt", { diameter: 1, segments: 8 }, scene);
  tailBase.material = FX.glowMat("btm", LOOK.fx2); tailBase.material.alpha = 0.7; tailBase.position.y = -100;
  const bullets = Array.from({ length: 260 }, (_, i) => {
    const core = coreBase.createInstance("b" + i), tail = tailBase.createInstance("t" + i);
    core.setEnabled(false); tail.setEnabled(false);
    core.scaling.setAll(P.bulletRadius * 1.8); tail.scaling = V(0.1, 0.1, 0.8);
    return { core, tail, pos: V(0, 0, 0), vel: V(0, 0, 0), life: 0, on: false };
  });
  let bi = 0;
  function shoot(from, dir) {
    const b = bullets[bi]; bi = (bi + 1) % bullets.length;
    b.pos.copyFrom(from); b.vel = dir.scale(P.bulletSpeed); b.life = P.bulletLife; b.on = true;
    b.core.setEnabled(true); b.tail.setEnabled(true);
  }
  function killBullet(b) { b.on = false; b.core.setEnabled(false); b.tail.setEnabled(false); }

  // --- 必殺技: 大きな炎の玉。当たる・地面・寿命で範囲爆発 ---
  const orb = BABYLON.MeshBuilder.CreateSphere("orb", { diameter: 1, segments: 16 }, scene);
  orb.material = FX.glowMat("orbm", "#ffffff"); orb.scaling.setAll(SP.radius * 1.4); orb.setEnabled(false);
  const orbOuter = BABYLON.MeshBuilder.CreateSphere("orbo", { diameter: 1, segments: 16 }, scene);
  orbOuter.material = FX.glowMat("orbom", LOOK.fx); orbOuter.material.alpha = 0.5; orbOuter.parent = orb; orbOuter.scaling.setAll(1.9);
  const trail = FX.stream("trail", { cap: 1200, size: [0.25, 0.7], life: [0.25, 0.55], power: [0.3, 1.5], emitR: 0.35, endSize: 0 });
  trail.color1 = FX.C4(LOOK.fx); trail.color2 = FX.C4(LOOK.fx2); trail.emitter = orb;
  const sp = { on: false, pos: V(0, 0, 0), vel: V(0, 0, 0), life: 0 };

  function special(from, aim) {
    if (S.cd > 0) return;
    S.cd = SP.cooldown;
    Object.assign(sp, { on: true, pos: from.clone(), vel: aim.subtract(from).normalize().scale(SP.speed), life: SP.life });
    orb.setEnabled(true); trail.emitRate = 500;
    FX.ring(from, LOOK.fx2, 2.2, 0.3); FX.flash(from, "#ffffff", 0.9, 0.12); FX.addShake(0.08);
  }
  function explode(at, direct) {
    sp.on = false; orb.setEnabled(false); trail.emitRate = 0;
    if (direct) { const sc = ENEMIES.damage(direct, SP.direct, at, LOOK.fx2); if (sc) { S.score += sc; S.kills++; } }
    for (const e of ENEMIES.list.slice()) {
      if (e.alive && BABYLON.Vector3.Distance(at, e.root.position) < SP.blastRadius + e.r) {
        const sc = ENEMIES.damage(e, SP.blast, e.root.position, LOOK.fx);
        if (sc) { S.score += sc; S.kills++; }
      }
    }
    FX.burst("spark", at, 160, LOOK.fx2, "#ffffff"); FX.burst("ember", at, 90, LOOK.fx, LOOK.fx2); FX.burst("blob", at, 30, "#ffffff", LOOK.fx);
    FX.flash(at, "#ffffff", 3.2, 0.22); FX.ring(at, LOOK.fx2, SP.blastRadius * 2.6, 0.45); FX.ring(at, LOOK.fx, SP.blastRadius * 3.6, 0.7);
    FX.lightFlash(at, LOOK.fx, 8); FX.addShake(D.FX.shake.special); FX.hitstop(D.FX.hitstop.special);
  }

  // --- 注目(Shift): 範囲内で一番強い敵。もう一度で外す ---
  function toggleLock() {
    if (S.lock) { S.lock = null; return; }
    const e = ENEMIES.strongest(S.pos, LK.range);
    if (!e) return;
    const t = e.root.position;
    S.lock = e; S.lockAng = Math.atan2(S.pos.x - t.x, S.pos.z - t.z);
    S.lockDist = clamp(Math.hypot(S.pos.x - t.x, S.pos.z - t.z), LK.minDist, LK.maxDist);
    FX.ring(t, LOOK.fx, e.r * 5, 0.35);
  }

  // --- 入力 ---
  addEventListener("keydown", (ev) => {
    keys[ev.code] = true;
    if (!S.started || S.paused || ev.repeat) return;
    if (ev.key === "Shift") toggleLock();
    if (ev.key === "Enter") S.wantSpecial = true;
  });
  addEventListener("keyup", (ev) => (keys[ev.code] = false));
  canvas.addEventListener("click", () => { if (!DEMO) canvas.requestPointerLock(); });
  document.addEventListener("pointerlockchange", () => {
    const on = document.pointerLockElement === canvas;
    S.started = S.started || on; S.paused = !on;
    $("start").style.display = on ? "none" : "flex";
    $("start").querySelector("b").textContent = S.started ? "クリックで再開" : "クリックで開始";
  });
  document.addEventListener("mousemove", (ev) => {
    if (document.pointerLockElement !== canvas || S.lock) return;
    S.yaw += ev.movementX * CM.sens;
    S.pitch = clamp(S.pitch + ev.movementY * CM.sens, CM.pitchMin, CM.pitchMax);
  });
  if (DEMO) $("start").style.display = "none";

  // --- 1フレーム ---
  function step(dt) {
    S.time += dt; S.cd = Math.max(0, S.cd - dt);
    if (S.lock && (!S.lock.alive || BABYLON.Vector3.Distance(S.pos, S.lock.root.position) > LK.lose)) S.lock = null;
    if (DEMO) demo(dt);

    const input = (keys.KeyD || keys.ArrowRight ? 1 : 0) - (keys.KeyA || keys.ArrowLeft ? 1 : 0);
    if (S.lock) {
      const t = S.lock.root.position;
      S.lockAng -= (input * LK.strafe / S.lockDist) * dt;
      const want = V(t.x + Math.sin(S.lockAng) * S.lockDist, P.hover, t.z + Math.cos(S.lockAng) * S.lockDist);
      S.pos = BABYLON.Vector3.Lerp(S.pos, want, Math.min(1, dt * 6));
      const yawT = Math.atan2(t.x - S.pos.x, t.z - S.pos.z);
      S.yaw += wrapPI(yawT - S.yaw) * Math.min(1, dt * LK.turn);
      const pitchT = Math.atan2(S.pos.y + CM.height - t.y, S.lockDist + CM.dist) + 0.08;
      S.pitch += (pitchT - S.pitch) * Math.min(1, dt * LK.turn);
    } else {
      S.pos.z += P.advance * dt;
      S.pos.x += (clamp(S.pos.x, -P.corridor, P.corridor) - S.pos.x) * Math.min(1, dt * 2);
    }
    S.strafe += ((S.lock ? input : 0) - S.strafe) * Math.min(1, dt * 8);

    // 体と羽
    const root = girl.root;
    root.position.set(S.pos.x, S.pos.y + Math.sin(S.time * 2.4) * 0.06, S.pos.z);
    root.rotation.y = S.yaw; root.rotation.z = -S.strafe * 0.18;
    const f = Math.sin(S.time * 10) * 0.45;
    if (girl.wings.length) { girl.wings[0].rotation.y = Math.PI + 0.4 + f; girl.wings[1].rotation.y = -0.4 - f; }

    // カメラ(肩ごし)
    const cp = Math.cos(S.pitch), L = V(Math.sin(S.yaw) * cp, -Math.sin(S.pitch), Math.cos(S.yaw) * cp);
    const right = V(Math.cos(S.yaw), 0, -Math.sin(S.yaw));
    const camPos = S.pos.add(V(0, CM.height, 0)).subtract(L.scale(CM.dist)).add(right.scale(CM.shoulder));
    camPos.y = Math.max(0.35, camPos.y);
    cam.position = camPos.add(FX.shakeOffset());
    cam.setTarget(cam.position.add(L));

    // 狙う点: 注目中は敵、それ以外は画面中央の先
    let aim;
    if (S.lock) aim = S.lock.root.position.clone();
    else {
      let t = ENEMIES.rayHit(camPos, L, 90).t;
      if (L.y < 0) t = Math.min(t, -camPos.y / L.y);
      aim = camPos.add(L.scale(t));
    }
    root.computeWorldMatrix(true);
    const mz = BABYLON.Vector3.TransformCoordinates(girl.muzzle, root.getWorldMatrix());
    const dir = aim.subtract(mz).normalize();
    muzzleGlow.position.copyFrom(mz); muzzleGlow.scaling.setAll(0.16 + Math.random() * 0.12);

    // 弾幕は常に撃ち続ける
    S.fireT += dt;
    while (S.fireT >= P.fireEvery) {
      S.fireT -= P.fireEvery;
      for (let k = 0; k < P.perShot; k++) {
        const a = (k - (P.perShot - 1) / 2) * P.spread + (Math.random() - 0.5) * P.jitter;
        const d = V(dir.x * Math.cos(a) + dir.z * Math.sin(a), dir.y + (Math.random() - 0.5) * P.jitter, -dir.x * Math.sin(a) + dir.z * Math.cos(a));
        shoot(mz, d.normalize());
      }
    }
    if (S.wantSpecial) { special(mz, aim); S.wantSpecial = false; }

    for (const b of bullets) {
      if (!b.on) continue;
      b.pos.addInPlace(b.vel.scale(dt)); b.life -= dt;
      if (b.life <= 0) { killBullet(b); continue; }
      if (b.pos.y < 0) { FX.burst("spark", b.pos, 4, LOOK.fx, LOOK.fx2); killBullet(b); continue; }
      for (const e of ENEMIES.list) {
        if (!e.alive) continue;
        const rr = e.r + P.bulletRadius;
        if (BABYLON.Vector3.DistanceSquared(b.pos, e.root.position) < rr * rr) {
          const sc = ENEMIES.damage(e, P.bulletDamage, b.pos, LOOK.fx2);
          if (sc) { S.score += sc; S.kills++; }
          killBullet(b); break;
        }
      }
      if (!b.on) continue;
      b.core.position.copyFrom(b.pos);
      b.tail.position.copyFrom(b.pos.subtract(b.vel.scale(0.009)));
      b.tail.lookAt(b.pos.add(b.vel));
    }

    if (sp.on) {
      sp.pos.addInPlace(sp.vel.scale(dt)); sp.life -= dt; orb.position.copyFrom(sp.pos);
      orb.rotation.y += dt * 8; orbOuter.scaling.setAll(1.8 + Math.sin(S.time * 40) * 0.25);
      const hit = ENEMIES.list.find((e) => e.alive && BABYLON.Vector3.Distance(sp.pos, e.root.position) < e.r + SP.radius);
      if (hit || sp.pos.y < 0.2 || sp.life <= 0) explode(sp.pos.clone(), hit);
    }

    ENEMIES.update(dt, S.time, S.pos);
    WORLD.update(S.pos);
  }

  // --- デモ(?demo): 撮影用に自動で動かす ---
  function demo() {
    S.yaw = Math.sin(S.time * 0.5) * 0.25;
    if (S.time > 3 && !S.lock && Math.floor(S.time) % 6 === 3) toggleLock();
    if (S.cd <= 0 && S.time > 1.5) S.wantSpecial = true;
    keys.KeyD = S.lock && Math.floor(S.time / 2) % 2 === 0;
  }

  // --- HUD ---
  const vp = new BABYLON.Viewport(0, 0, 1, 1);
  function hud() {
    $("score").textContent = S.score.toLocaleString();
    $("kills").textContent = S.kills;
    $("spbar").style.width = (100 * (1 - S.cd / SP.cooldown)) + "%";
    $("sp").classList.toggle("ready", S.cd <= 0);
    $("cross").style.display = S.lock ? "none" : "block";
    const lk = $("lock"), rt = $("reticle");
    if (S.lock) {
      lk.style.display = rt.style.display = "block";
      $("lockname").textContent = S.lock.t.name;
      $("lockhp").style.width = (100 * Math.max(0, S.lock.hp) / S.lock.maxHp) + "%";
      vp.width = canvas.clientWidth; vp.height = canvas.clientHeight;
      const p = BABYLON.Vector3.Project(S.lock.root.position, BABYLON.Matrix.IdentityReadOnly, scene.getTransformMatrix(), vp);
      const sz = 40 + S.lock.r * 60;
      Object.assign(rt.style, { left: p.x + "px", top: p.y + "px", width: sz + "px", height: sz + "px" });
    } else lk.style.display = rt.style.display = "none";
  }

  step(1 / 60);   // 開始前の画面でもカメラとキャラを置いておく
  // 撮影用: ?demo=秒 でその秒数ぶん描画なしで進める(ヘッドレスは数コマしか描かないため)
  const WARM = parseFloat(new URLSearchParams(location.search).get("demo")) || 0;
  for (let t = 0; t < WARM; t += 1 / 30) step(FX.update(1 / 30) / 30);
  engine.runRenderLoop(() => {
    const real = DEMO ? 1 / 30 : Math.min(0.05, engine.getDeltaTime() / 1000);  // デモは撮影が遅くても話が進むよう固定
    const k = FX.update(real);
    if (S.started && !S.paused) step(real * k);
    scene.render();
    hud();
  });
  addEventListener("resize", () => engine.resize());
})();

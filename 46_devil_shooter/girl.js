// girl.js — 美少女をプリミティブで組む(Babylon.js)。1=1m、Y上、足元が原点、正面 +Z。
// GIRL.build(scene, d) → { root, muzzle, wings }。d.armDir="front" で撃つ腕が正面向き。d は mockups.html / defs.js の見た目定義。
window.GIRL = (() => {
  const V = (x, y, z) => new BABYLON.Vector3(x, y, z);
  const C = (h) => BABYLON.Color3.FromHexString(h);

  function matMaker(scene) {
    const cache = {};
    return (hex, o = {}) => {
      const key = hex + JSON.stringify(o);
      if (cache[key]) return cache[key];
      const m = new BABYLON.StandardMaterial(key, scene);
      const c = C(hex);
      m.diffuseColor = c;
      m.specularColor = new BABYLON.Color3(0.06, 0.06, 0.06);
      m.ambientColor = c.scale(0.6);           // 影側を持ち上げてアニメ寄りに(ambient は光らない)
      if (o.glow) m.emissiveColor = c.scale(o.glow);
      if (o.alpha != null) m.alpha = o.alpha;
      if (o.two) m.backFaceCulling = false;
      return (cache[key] = m);
    };
  }

  // XY 平面の多角形を中心から扇で張る(星・ハート・羽)
  function fan(name, pts, scene) {
    const pos = [0, 0, 0], idx = [], nor = [];
    pts.forEach((p) => pos.push(p[0], p[1], 0));
    for (let i = 0; i < pts.length; i++) idx.push(0, 1 + i, 1 + ((i + 1) % pts.length));
    BABYLON.VertexData.ComputeNormals(pos, idx, nor);
    const vd = new BABYLON.VertexData();
    vd.positions = pos; vd.indices = idx; vd.normals = nor;
    const m = new BABYLON.Mesh(name, scene);
    vd.applyToMesh(m);
    return m;
  }
  const SHAPES = {
    star: (r1 = 1, r2 = 0.45, k = 5) =>
      Array.from({ length: k * 2 }, (_, i) => {
        const a = Math.PI / 2 + (i * Math.PI) / k, r = i % 2 ? r2 : r1;
        return [r * Math.cos(a), r * Math.sin(a)];
      }),
    heart: (n = 40) =>
      Array.from({ length: n }, (_, i) => {
        const t = (i / n) * Math.PI * 2;
        return [(16 * Math.sin(t) ** 3) / 17, (13 * Math.cos(t) - 5 * Math.cos(2 * t) - 2 * Math.cos(3 * t) - Math.cos(4 * t)) / 17 + 0.1];
      }),
    flower: (n = 60) =>
      Array.from({ length: n }, (_, i) => {
        const t = (i / n) * Math.PI * 2, r = 0.55 + 0.45 * Math.abs(Math.cos(2.5 * t));
        return [r * Math.cos(t), r * Math.sin(t)];
      }),
    batwing: () => [[0, 0.2], [0.35, 0.55], [0.75, 0.6], [1, 0.35], [0.8, 0.15], [0.7, -0.2], [0.5, -0.05], [0.35, -0.3], [0.2, -0.05], [0, -0.1]],
  };

  function build(scene, d) {
    const root = new BABYLON.TransformNode("girl", scene);
    const M = matMaker(scene);
    const line = C(d.line || "#2a1830");
    const add = (mesh, hex, o = {}) => {
      mesh.material = M(hex, o);
      mesh.parent = root;
      if (!o.noLine) { mesh.renderOutline = true; mesh.outlineWidth = o.lw || 0.005; mesh.outlineColor = line; }
      return mesh;
    };
    const sph = (pos, s, hex, o) => {
      const m = BABYLON.MeshBuilder.CreateSphere("s", { diameter: 1, segments: 18 }, scene);
      m.position = pos; m.scaling = V(...s);
      return add(m, hex, o);
    };
    const cap = (a, b, r, hex, o) => {
      const dir = b.subtract(a), len = dir.length();
      const m = BABYLON.MeshBuilder.CreateCapsule("c", { height: len + 2 * r, radius: r, tessellation: 14, subdivisions: 1 }, scene);
      m.position = a.add(b).scale(0.5);
      m.rotationQuaternion = new BABYLON.Quaternion();
      BABYLON.Quaternion.FromUnitVectorsToRef(V(0, 1, 0), dir.scale(1 / len), m.rotationQuaternion);
      return add(m, hex, o);
    };
    const cyl = (pos, opt, hex, o) => {
      const m = BABYLON.MeshBuilder.CreateCylinder("y", { tessellation: 18, ...opt }, scene);
      m.position = pos;
      return add(m, hex, o);
    };
    const box = (pos, size, hex, o, rot) => {
      const m = BABYLON.MeshBuilder.CreateBox("b", { width: size[0], height: size[1], depth: size[2] }, scene);
      m.position = pos; if (rot) m.rotation = V(...rot);
      return add(m, hex, o);
    };
    const shape = (pts, pos, s, hex, o, rot) => {
      const m = fan("f", pts, scene);
      m.position = pos; m.scaling = V(s, s, s); if (rot) m.rotation = V(...rot);
      return add(m, hex, { two: true, ...o });
    };

    // --- 脚・スカート・胴 ---
    for (const s of [-1, 1]) {
      cap(V(s * 0.06, 0.05, 0), V(s * 0.065, 0.44, 0), 0.042, d.legs);
      sph(V(s * 0.06, 0.035, 0.025), [0.09, 0.07, 0.15], d.shoes);
    }
    const sk = d.skirt, skH = d.skirtH || 0.24, skTop = 0.63;
    cyl(V(0, skTop - skH / 2, 0), { height: skH, diameterTop: 0.21, diameterBottom: d.skirtW || 0.5, tessellation: 14 }, sk);
    if (d.frill) {
      const t = BABYLON.MeshBuilder.CreateTorus("fr", { diameter: (d.skirtW || 0.5) - 0.01, thickness: 0.035, tessellation: 28 }, scene);
      t.position = V(0, skTop - skH, 0); t.scaling.y = 0.6; add(t, d.frill);
    }
    cyl(V(0, 0.72, 0), { height: 0.2, diameterTop: 0.2, diameterBottom: 0.17 }, d.top);
    sph(V(0, 0.805, 0), [0.24, 0.07, 0.18], d.top);                         // 肩
    for (const s of [-1, 1]) sph(V(s * 0.04, 0.775, 0.095), [0.065, 0.04, 0.03], d.ribbon); // 胸のリボン
    sph(V(0, 0.775, 0.1), [0.03, 0.03, 0.03], d.ribbon);
    cyl(V(0, 0.84, 0), { height: 0.07, diameter: 0.06 }, d.skin);

    // --- 腕: 左(画面右)は前へ伸ばして撃つ、右は下ろす ---
    const sr = d.sleeveR || 0.034;
    cap(V(0.11, 0.79, 0), V(0.15, 0.67, 0.02), sr, d.sleeve);
    cap(V(0.15, 0.67, 0.02), V(0.16, 0.56, 0.06), 0.028, d.skin);
    sph(V(0.16, 0.54, 0.07), [0.06, 0.06, 0.06], d.skin);
    const front = d.armDir === "front";                 // ゲームでは正面(+Z)へ腕を伸ばす
    const ad = front ? V(0, 0, 1) : V(-1, 0, 0);
    const hand = front ? V(-0.1, 0.8, 0.4) : V(-0.49, 0.81, 0.1);
    const elbow = front ? V(-0.13, 0.8, 0.2) : V(-0.29, 0.8, 0.05);
    cap(V(-0.11, 0.79, 0), elbow, sr, d.sleeve);
    cap(elbow, hand.subtract(ad.scale(0.03)), 0.028, d.skin);
    sph(hand, [0.065, 0.065, 0.065], d.skin);
    if (d.sleeveR) for (const x of [0.13, -0.2]) cyl(V(x, 0.7, x > 0 ? 0 : 0.03), { height: 0.2, diameterTop: 0.06, diameterBottom: 0.16 }, d.sleeve); // 袖の垂れ

    // --- 武器 → 銃口 ---
    let muzzle = hand.add(ad.scale(0.08));
    if (d.weapon === "wand") {
      cap(hand.add(V(0.02, -0.02, 0)), hand.add(V(-0.25, 0.02, 0)), 0.012, "#ffffff");
      muzzle = hand.add(V(-0.3, 0.03, 0));
      shape(SHAPES.star(), muzzle, 0.07, d.fx2, { glow: 0.9 });
    } else if (d.weapon === "gun") {
      box(hand.add(V(-0.12, 0.03, 0)), [0.24, 0.07, 0.06], "#e8eef8");
      box(hand.add(V(-0.13, 0.03, 0.033)), [0.2, 0.012, 0.004], d.fx, { glow: 1, noLine: true });
      muzzle = hand.add(V(-0.26, 0.03, 0));
    } else if (d.weapon === "ofuda") {
      box(hand.add(V(-0.03, 0.06, 0.01)), [0.06, 0.13, 0.004], "#fffaf0", {}, [0, 0, 0.4]);
      box(hand.add(V(-0.03, 0.06, 0.013)), [0.012, 0.09, 0.002], "#d01c2c", { noLine: true }, [0, 0, 0.4]);
      muzzle = hand.add(V(-0.1, 0.1, 0));
    } else if (d.weapon === "claw") {
      sph(hand.add(ad.scale(0.07)), [0.1, 0.1, 0.1], d.fx, { glow: 1, noLine: true, alpha: 0.85 });
      muzzle = hand.add(ad.scale(0.08));
    }

    // --- 頭・顔 ---
    const hc = V(0, 0.99, 0), R = 0.18;
    sph(hc, [0.36, 0.345, 0.34], d.skin);
    for (const s of [-1, 1]) {
      const x = s * 0.068, y = hc.y - 0.02, z = Math.sqrt(R * R - x * x - 0.0004) * 0.944;
      sph(V(x, y, z - 0.008), [0.056, 0.078, 0.03], "#ffffff", { lw: 0.003 });
      sph(V(x, y - 0.006, z - 0.001), [0.046, 0.064, 0.02], d.eye, { noLine: true });
      sph(V(x, y - 0.01, z + 0.004), [0.024, 0.036, 0.012], "#1a0a1a", { noLine: true });
      sph(V(x - s * 0.01, y + 0.016, z + 0.009), [0.016, 0.018, 0.008], "#ffffff", { glow: 0.8, noLine: true });
      box(V(x, y + 0.04, z - 0.002), [0.064, 0.012, 0.016], d.line || "#2a1830", { noLine: true }, [0, 0, -s * 0.15]);
      const bl = BABYLON.MeshBuilder.CreateDisc("bl", { radius: 0.024, tessellation: 20 }, scene);
      bl.position = V(s * 0.105, hc.y - 0.06, 0.142); bl.rotation.y = Math.PI + s * 0.6; bl.scaling.y = 0.6;
      add(bl, "#ff6080", { alpha: 0.45, noLine: true, two: true });
    }
    sph(V(0, hc.y - 0.09, 0.158), [0.028, 0.012, 0.01], "#c04058", { noLine: true });

    // --- 髪 ---
    const H = d.hair;
    sph(V(0, hc.y + 0.01, -0.055), [0.4, 0.4, 0.36], H);
    sph(V(0, hc.y + 0.09, 0.02), [0.385, 0.2, 0.33], H);
    for (let i = -2; i <= 2; i++) {
      const m = cyl(V(i * 0.058, hc.y + 0.075 - (i === 0 ? 0.015 : 0), 0.15 - Math.abs(i) * 0.018), { height: 0.11, diameterTop: 0.07, diameterBottom: 0, tessellation: 8 }, H);
      m.rotation = V(0.35, 0, i * 0.12);
    }
    for (const s of [-1, 1]) cap(V(s * 0.165, hc.y + 0.02, 0.05), V(s * 0.155, hc.y - 0.15, 0.08), 0.028, H);
    if (d.style === "twintail") {
      for (const s of [-1, 1]) {
        cap(V(s * 0.2, hc.y + 0.07, -0.05), V(s * 0.33, hc.y - 0.22, -0.08), 0.075, H);
        cap(V(s * 0.33, hc.y - 0.22, -0.08), V(s * 0.3, hc.y - 0.5, -0.05), 0.055, H);
        sph(V(s * 0.19, hc.y + 0.09, -0.04), [0.07, 0.07, 0.07], d.ribbon);
      }
    } else if (d.style === "bob") {
      sph(V(0, hc.y - 0.09, -0.03), [0.42, 0.2, 0.38], H);
    } else if (d.style === "long") {
      const m = cap(V(0, hc.y - 0.02, -0.11), V(0, 0.5, -0.13), 0.15, H);
      m.scaling = V(1.35, 1, 0.55);
      for (const s of [-1, 1]) box(V(s * 0.168, hc.y - 0.1, 0.07), [0.03, 0.2, 0.06], H);
    }

    // --- 小物 ---
    const acc = d.acc || [];
    if (acc.includes("starclip")) shape(SHAPES.star(), V(0.13, hc.y + 0.12, 0.13), 0.05, d.fx2, { glow: 0.6 }, [0, -0.5, 0.3]);
    if (acc.includes("headset")) for (const s of [-1, 1]) {
      const m = cyl(V(s * 0.2, hc.y, 0), { height: 0.04, diameter: 0.1 }, "#e8eef8"); m.rotation.z = Math.PI / 2;
      const r = cyl(V(s * 0.222, hc.y, 0), { height: 0.004, diameter: 0.07 }, d.fx, { glow: 1, noLine: true }); r.rotation.z = Math.PI / 2;
      box(V(s * 0.21, hc.y + 0.1, -0.02), [0.015, 0.14, 0.02], "#e8eef8", {}, [0, 0, -s * 0.25]);
    }
    if (acc.includes("thrusters")) for (const s of [-1, 1]) {
      box(V(s * 0.09, 0.74, -0.14), [0.09, 0.2, 0.08], "#e8eef8", {}, [0.2, 0, 0]);
      cyl(V(s * 0.09, 0.62, -0.16), { height: 0.03, diameter: 0.07 }, d.fx, { glow: 1.2, noLine: true });
      box(V(s * 0.28, 0.86, -0.17), [0.36, 0.05, 0.02], "#d8e0f0", {}, [0, 0, s * 0.45]);
      box(V(s * 0.27, 0.76, -0.17), [0.3, 0.012, 0.025], d.fx, { glow: 1, noLine: true }, [0, 0, s * 0.3]);
    }
    if (acc.includes("bigbow")) for (const s of [-1, 1]) sph(V(s * 0.09, hc.y + 0.1, -0.2), [0.14, 0.09, 0.04], d.ribbon, {}, null);
    if (acc.includes("horns")) for (const s of [-1, 1]) {
      const m = cyl(V(s * 0.1, hc.y + 0.2, 0.02), { height: 0.14, diameterTop: 0, diameterBottom: 0.045, tessellation: 10 }, "#2a1830");
      m.rotation.z = -s * 0.5;
    }
    const wings = [];
    if (acc.includes("batwings")) for (const s of [-1, 1])
      wings[wings.length] = shape(SHAPES.batwing(), V(s * 0.06, 0.78, -0.16), 0.45, "#2a1838", {}, [0, s > 0 ? -0.4 : Math.PI + 0.4, 0.15 * s]);

    return { root, muzzle, wings };
  }

  return { build, fan, SHAPES, V, C };
})();

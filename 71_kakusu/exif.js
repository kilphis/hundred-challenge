// JPEG の EXIF を読む/作る。読むのは「この写真に何が入っているか」を見せるため。
// 書き出しは canvas の再エンコードなので、ここで読んだものは全部消える。
const EXIF = (() => {
  const TYPE_SIZE = { 1: 1, 2: 1, 3: 2, 4: 4, 5: 8, 7: 1, 9: 4, 10: 8 };

  function findTiff(dv) {
    if (dv.byteLength < 4 || dv.getUint16(0) !== 0xffd8) return null;
    let p = 2;
    while (p + 4 < dv.byteLength) {
      if (dv.getUint8(p) !== 0xff) return null;
      const marker = dv.getUint8(p + 1);
      const len = dv.getUint16(p + 2);
      if (marker === 0xe1 && dv.getUint32(p + 4) === 0x45786966) return p + 10; // "Exif"
      if (marker === 0xda) return null;
      p += 2 + len;
    }
    return null;
  }

  function parse(buf) {
    const dv = new DataView(buf);
    const t = findTiff(dv);
    if (t == null) return { found: false };
    const le = dv.getUint16(t) === 0x4949;
    const u16 = (o) => dv.getUint16(t + o, le);
    const u32 = (o) => dv.getUint32(t + o, le);
    const readIfd = (off) => {
      const out = {};
      const n = u16(off);
      for (let i = 0; i < n; i++) {
        const e = off + 2 + i * 12;
        const tag = u16(e), type = u16(e + 2), cnt = u32(e + 4);
        const size = (TYPE_SIZE[type] || 1) * cnt;
        const vo = size > 4 ? u32(e + 8) : e + 8;
        if (type === 2) {
          let s = '';
          for (let k = 0; k < cnt - 1; k++) s += String.fromCharCode(dv.getUint8(t + vo + k));
          out[tag] = s.trim();
        } else if (type === 5) {
          const r = [];
          for (let k = 0; k < cnt; k++) r.push(u32(vo + k * 8) / (u32(vo + k * 8 + 4) || 1));
          out[tag] = r;
        } else if (type === 3) out[tag] = u16(vo);
        else if (type === 4) out[tag] = u32(vo);
      }
      return out;
    };
    const ifd0 = readIfd(u32(4));
    const exif = ifd0[0x8769] ? readIfd(ifd0[0x8769]) : {};
    const gps = ifd0[0x8825] ? readIfd(ifd0[0x8825]) : null;
    const dms = (a, ref) => a && a.length === 3
      ? (a[0] + a[1] / 60 + a[2] / 3600) * (ref === 'S' || ref === 'W' ? -1 : 1) : null;
    const lat = gps ? dms(gps[2], gps[1]) : null;
    const lon = gps ? dms(gps[4], gps[3]) : null;
    return {
      found: true,
      make: ifd0[0x010f] || '', model: ifd0[0x0110] || '',
      date: exif[0x9003] || ifd0[0x0132] || '',
      software: ifd0[0x0131] || '',
      gps: lat != null && lon != null ? { lat, lon } : null,
    };
  }

  // 位置情報だけを持つ最小の EXIF を JPEG に差し込む(サンプル画像用)
  function build(jpegBytes, lat, lon) {
    const rat = (v) => { const d = Math.floor(Math.abs(v)); const m = Math.floor((Math.abs(v) - d) * 60);
      const s = Math.round(((Math.abs(v) - d) * 60 - m) * 60 * 100); return [d, 1, m, 1, s, 100]; };
    const tiff = new DataView(new ArrayBuffer(128));
    let o = 0;
    const w16 = (v) => { tiff.setUint16(o, v, true); o += 2; };
    const w32 = (v) => { tiff.setUint32(o, v, true); o += 4; };
    w16(0x4949); w16(42); w32(8);
    w16(1); w16(0x8825); w16(4); w32(1); w32(26); w32(0);          // IFD0 → GPS
    w16(4);
    w16(1); w16(2); w32(2); tiff.setUint8(o, lat < 0 ? 83 : 78); o += 4;   // N/S
    w16(2); w16(5); w32(3); w32(80);
    w16(3); w16(2); w32(2); tiff.setUint8(o, lon < 0 ? 87 : 69); o += 4;   // E/W
    w16(4); w16(5); w32(3); w32(104);
    w32(0);
    o = 80; rat(lat).forEach(w32); rat(lon).forEach(w32);
    const body = new Uint8Array(tiff.buffer, 0, 128);
    const seg = new Uint8Array(4 + 6 + body.length);
    seg.set([0xff, 0xe1, ((6 + body.length + 2) >> 8) & 255, (6 + body.length + 2) & 255,
      0x45, 0x78, 0x69, 0x66, 0, 0]);
    seg.set(body, 10);
    const out = new Uint8Array(jpegBytes.length + seg.length);
    out.set(jpegBytes.subarray(0, 2), 0);
    out.set(seg, 2);
    out.set(jpegBytes.subarray(2), 2 + seg.length);
    return out;
  }

  return { parse, build };
})();

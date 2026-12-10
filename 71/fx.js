// 隠す処理。元画像(src)は触らず、四角のリスト(rects)を毎回上から描き直す。
const FX = (() => {
  const tmp = document.createElement('canvas');
  const tctx = tmp.getContext('2d', { willReadFrequently: false });

  function block(r) { return Math.max(6, Math.round(Math.min(r.w, r.h) / 8)); }

  // 小さく縮めてから戻す。smooth=false なら角ばる(モザイク)、true ならなめらか(ぼかし)
  function pixelate(ctx, src, r, smooth) {
    const b = block(r);
    tmp.width = Math.max(1, Math.ceil(r.w / b));
    tmp.height = Math.max(1, Math.ceil(r.h / b));
    tctx.imageSmoothingEnabled = true;
    tctx.imageSmoothingQuality = 'high';
    tctx.drawImage(src, r.x, r.y, r.w, r.h, 0, 0, tmp.width, tmp.height);
    ctx.imageSmoothingEnabled = smooth;
    ctx.drawImage(tmp, 0, 0, tmp.width, tmp.height, r.x, r.y, r.w, r.h);
    ctx.imageSmoothingEnabled = true;
  }

  function draw(ctx, src, w, h, rects) {
    ctx.clearRect(0, 0, w, h);
    ctx.drawImage(src, 0, 0, w, h);
    for (const r of rects) {
      if (r.mode === 'fill') { ctx.fillStyle = '#000'; ctx.fillRect(r.x, r.y, r.w, r.h); }
      else if (r.mode === 'mosaic') pixelate(ctx, src, r, false);
      else pixelate(ctx, src, r, true);
    }
  }

  return { draw };
})();

// ギャラリーの格子の寸法(純関数。DOM に依らないので node でテストできる)。使うのは screens/gallery_pane.js。
import { D } from "./defs.js";

/** 幅から列数を決める(D.gallery.cols = [[この幅まで, 列数], …]) */
export function colsFor(w, table = D.gallery.cols) { return (table.find(([max]) => w <= max) ?? table[table.length - 1])[1]; }
/** 格子の寸法。タイルの幅 tw・縮小率 k・本体の高さ bh */
export function gridFor(w, { design = D.gallery.design, gap = D.gallery.gap, cols = D.gallery.cols } = {}) {
  const n = colsFor(w, cols), tw = Math.max(80, Math.floor((w - gap * (n - 1)) / n)), k = tw / design.w;
  return { cols: n, tw, k, bh: Math.round(design.h * k) };
}

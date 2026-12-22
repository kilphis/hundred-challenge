import { MODE_LABEL, type Mode } from './flight';

const css = `
#hud{position:fixed;inset:0;pointer-events:none;font:13px/1.6 -apple-system,"Hiragino Sans",sans-serif;color:#1c2733}
#hud .box{position:absolute;background:#ffffffd9;border-radius:10px;padding:8px 12px;box-shadow:0 1px 8px #0002}
#hud .tl{left:14px;top:14px;min-width:150px}
#hud .mode{font-size:22px;font-weight:700;letter-spacing:.04em}
#hud .bl{left:14px;bottom:14px;color:#3d4b5a}
#hud .tr{right:14px;top:14px;pointer-events:auto;cursor:pointer;user-select:none}
#hud .tr b{display:inline-block;background:#1c2733;color:#fff;border-radius:4px;padding:0 7px;margin-right:6px}
#pause{position:fixed;inset:0;background:#ffffffcc;display:none;align-items:center;justify-content:center;font:15px -apple-system,"Hiragino Sans",sans-serif;color:#1c2733;z-index:5}
#pause .card{background:#fff;border-radius:12px;padding:20px 28px;box-shadow:0 2px 16px #0003;text-align:center}
#pause button{margin-top:10px;font:inherit;padding:6px 18px;border-radius:8px;border:1px solid #1c2733;background:#fff;cursor:pointer}`;

export function createHud(onLook: () => void, onResume: () => void) {
  document.head.insertAdjacentHTML('beforeend', `<style>${css}</style>`);
  document.body.insertAdjacentHTML('beforeend', `
  <div id="hud">
    <div class="box tl"><div class="mode" id="h-mode">-</div><div id="h-stat"></div></div>
    <div class="box tr" id="h-look"></div>
    <div class="box bl">Space: 羽ばたき(リズムで変わる)　速く連打=バタッ / 一定=パタパタ / やめる=ヒューン<br>間隔をそろえて連打(いいリズム)→ やめる = 弾丸の加速<br>A D: 旋回　W S: 上下　L: 昼↔夕焼け　R: やり直し　Esc: 一時停止</div>
  </div>
  <div id="pause"><div class="card"><div style="font-size:18px;font-weight:700">一時停止</div><button id="p-resume">再開(Esc)</button></div></div>`);
  const $ = (id: string) => document.getElementById(id)!;
  $('h-look').addEventListener('click', onLook);
  $('p-resume').addEventListener('click', onResume);
  return {
    update(mode: Mode, speed: number, height: number, lookKey: string, lookLabel: string, loaded: number) {
      $('h-mode').textContent = MODE_LABEL[mode];
      $('h-stat').textContent = `速さ ${speed.toFixed(0)} m/s ・ 高さ ${height.toFixed(0)} m ・ 街 ${loaded}%`;
      $('h-look').innerHTML = `<b>L</b>${lookKey}: ${lookLabel}`;
    },
    pause(on: boolean) { $('pause').style.display = on ? 'flex' : 'none'; },
  };
}

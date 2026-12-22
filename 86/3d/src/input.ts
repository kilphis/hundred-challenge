// キー入力。Space は「押した瞬間」だけを拾う(長押しの自動連打は数えない)。
export function createInput(hooks: { onTap: () => void; onLook: () => void; onReset: () => void; onPause: () => void }) {
  const down = new Set<string>();
  addEventListener('keydown', (e) => {
    if (e.code === 'Space') { e.preventDefault(); if (!e.repeat) hooks.onTap(); return; }
    if (e.repeat) { down.add(e.code); return; }
    down.add(e.code);
    if (e.code === 'KeyL') hooks.onLook();
    else if (e.code === 'KeyR') hooks.onReset();
    else if (e.code === 'Escape') hooks.onPause();
    if (e.code.startsWith('Arrow')) e.preventDefault();
  });
  addEventListener('keyup', (e) => down.delete(e.code));
  addEventListener('blur', () => down.clear());
  const axis = (neg: string[], pos: string[]) => (pos.some((k) => down.has(k)) ? 1 : 0) - (neg.some((k) => down.has(k)) ? 1 : 0);
  return {
    // 左が +(yaw の向きに合わせる)
    steer: () => ({ turn: axis(['KeyD', 'ArrowRight'], ['KeyA', 'ArrowLeft']), pitch: axis(['KeyS', 'ArrowDown'], ['KeyW', 'ArrowUp']) }),
  };
}

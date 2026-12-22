import { FX } from './defs';

// 音: 風の音(速さで高く大きく)・羽ばたき・いいリズム(コンボで1音ずつ上がる)・弾丸の加速。
// 効果音は asset1204 からコピーした wav(public/sfx)、風だけは雑音をその場で作る。
const FILES = ['combo_1', 'combo_2', 'combo_3', 'combo_4', 'combo_5', 'combo_6', 'combo_7', 'combo_8', 'move_dash', 'get_power'];

export function createAudio() {
  let ctx: AudioContext | null = null;
  const buffers = new Map<string, AudioBuffer>();
  let windGain: GainNode, windFilter: BiquadFilterNode, master: GainNode;

  /** 最初のキー入力のあとで呼ぶ(ブラウザは操作の前に音を出させない) */
  function start() {
    if (ctx) { if (ctx.state === 'suspended') ctx.resume(); return; }
    ctx = new AudioContext();
    master = ctx.createGain(); master.gain.value = 0.9; master.connect(ctx.destination);
    const len = ctx.sampleRate * 2, nb = ctx.createBuffer(1, len, ctx.sampleRate), d = nb.getChannelData(0);
    for (let i = 0; i < len; i++) d[i] = Math.random() * 2 - 1;
    const src = ctx.createBufferSource(); src.buffer = nb; src.loop = true;
    windFilter = ctx.createBiquadFilter(); windFilter.type = 'bandpass'; windFilter.Q.value = 0.7; windFilter.frequency.value = 400;
    windGain = ctx.createGain(); windGain.gain.value = 0;
    src.connect(windFilter).connect(windGain).connect(master); src.start();
    for (const f of FILES) fetch(`./sfx/${f}.wav`).then((r) => r.arrayBuffer()).then((b) => ctx!.decodeAudioData(b)).then((a) => buffers.set(f, a)).catch(() => {});
  }
  function play(name: string, gain: number, rate = 1) {
    const b = buffers.get(name); if (!ctx || !b) return;
    const s = ctx.createBufferSource(), g = ctx.createGain();
    s.buffer = b; s.playbackRate.value = rate; g.gain.value = gain;
    s.connect(g).connect(master); s.start();
  }
  return {
    start,
    /** k = 速さ/最高速(0〜1) */
    wind(k: number) {
      if (!ctx) return;
      const t = ctx.currentTime;
      windGain.gain.setTargetAtTime(FX.sfx.wind * Math.pow(k, 1.6), t, 0.15);
      windFilter.frequency.setTargetAtTime(350 + 2600 * k * k, t, 0.15);
    },
    flap() { play('move_dash', FX.sfx.flap * 0.5, 1.6 + Math.random() * 0.3); },
    good(combo: number) { play(`combo_${Math.min(8, Math.max(1, combo))}`, FX.sfx.good); },
    launch(power: number) { play('move_dash', FX.sfx.launch, 0.8); play('get_power', FX.sfx.launch * 0.5 * power); },
  };
}

// マイク録音。AudioWorklet で生のサンプルをそのまま集める(エコー消し・自動ゲインは切る)
const WORKLET = `
class Rec extends AudioWorkletProcessor {
  constructor(){ super(); this.buf = new Float32Array(2048); this.n = 0 }
  process(inputs){
    const ch = inputs[0] && inputs[0][0]
    if (!ch) return true
    for (let i = 0; i < ch.length; i++) {
      this.buf[this.n++] = ch[i]
      if (this.n === this.buf.length) {
        let e = 0; for (let k = 0; k < this.n; k++) e += this.buf[k] * this.buf[k]
        this.port.postMessage({ pcm: this.buf.slice(), rms: Math.sqrt(e / this.n) })
        this.n = 0
      }
    }
    return true
  }
}
registerProcessor('rec', Rec)`

export class Recorder {
  private ctx: AudioContext | null = null
  private stream: MediaStream | null = null
  private chunks: Float32Array[] = []
  sampleRate = 44100

  async start(deviceId: string | undefined, onLevel: (rms: number, seconds: number) => void) {
    this.stream = await navigator.mediaDevices.getUserMedia({
      audio: { deviceId: deviceId ? { exact: deviceId } : undefined, echoCancellation: false, noiseSuppression: false, autoGainControl: false },
    })
    this.ctx = new AudioContext()
    this.sampleRate = this.ctx.sampleRate
    const url = URL.createObjectURL(new Blob([WORKLET], { type: 'text/javascript' }))
    await this.ctx.audioWorklet.addModule(url)
    URL.revokeObjectURL(url)
    const src = this.ctx.createMediaStreamSource(this.stream)
    const node = new AudioWorkletNode(this.ctx, 'rec')
    this.chunks = []
    let total = 0
    node.port.onmessage = (e: MessageEvent<{ pcm: Float32Array; rms: number }>) => {
      this.chunks.push(e.data.pcm)
      total += e.data.pcm.length
      onLevel(e.data.rms, total / this.sampleRate)
    }
    src.connect(node) // 出力にはつながない(ハウリング防止)
  }

  stop(): Float32Array {
    this.stream?.getTracks().forEach((t) => t.stop())
    void this.ctx?.close()
    this.ctx = null; this.stream = null
    const n = this.chunks.reduce((s, c) => s + c.length, 0)
    const out = new Float32Array(n)
    let o = 0
    for (const c of this.chunks) { out.set(c, o); o += c.length }
    this.chunks = []
    return out
  }
}

export async function listMics(): Promise<{ id: string; label: string }[]> {
  const devs = await navigator.mediaDevices.enumerateDevices()
  return devs.filter((d) => d.kind === 'audioinput').map((d, i) => ({ id: d.deviceId, label: d.label || `マイク ${i + 1}` }))
}

/** 音声ファイル → モノラルの波形 */
export async function decodeFile(file: File): Promise<{ samples: Float32Array; sr: number }> {
  const ctx = new AudioContext()
  try {
    const buf = await ctx.decodeAudioData(await file.arrayBuffer())
    const out = new Float32Array(buf.length)
    for (let c = 0; c < buf.numberOfChannels; c++) {
      const d = buf.getChannelData(c)
      for (let i = 0; i < d.length; i++) out[i] += d[i] / buf.numberOfChannels
    }
    return { samples: out, sr: buf.sampleRate }
  } finally { void ctx.close() }
}

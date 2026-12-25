// 入口。/ws は部屋(Durable Object)へ、ほかは public/ をそのまま配る
import { Room } from './room.js'
export { Room }

export default {
  async fetch(request, env) {
    const url = new URL(request.url)
    if (url.pathname === '/ws') {
      const code = url.searchParams.get('room') ?? ''
      if (!/^[a-z0-9]{4}$/.test(code)) return new Response('bad room', { status: 400 })
      if (request.headers.get('Upgrade') !== 'websocket') return new Response('websocket only', { status: 426 })
      return env.ROOMS.get(env.ROOMS.idFromName(code)).fetch(request)
    }
    // ここから下は開発モード(./run.sh --develop)のときだけ。記録の保存は _devkit/serve.py に中継する
    if (env.DEVKIT && url.pathname.startsWith('/devkit/')) {
      return fetch(env.DEVKIT + url.pathname, {
        method: request.method, headers: request.headers,
        body: request.method === 'POST' ? await request.arrayBuffer() : undefined,
      })
    }
    const res = await env.ASSETS.fetch(request)
    if (env.DEVKIT && res.headers.get('content-type')?.includes('text/html')) {
      const tag = '<script src="/devkit/dev.js" data-app="95" data-save="/devkit/save" data-log="/devkit/log/" data-memo="pause"></script>'
      return new HTMLRewriter().on('head', { element: (e) => e.append(tag, { html: true }) }).transform(res)
    }
    return res
  },
}

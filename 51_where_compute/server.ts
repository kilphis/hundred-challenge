// A: サーバが計算して、全員に位置を送る。
// 使い方: deno run -A server.ts [玉の数]   → http://localhost:8051/
import { DT, makeWorld, step } from "./sim.js";

const N = Number(Deno.args[0] ?? 1000);
const world = makeWorld(N, 1);
const sockets = new Set<WebSocket>();
let clicks: { x: number; y: number }[] = [];

setInterval(() => {
  step(world, clicks);
  clicks = [];
  // 位置だけを Float32 で送る: 1フレームあたり N * 2 * 4 バイト
  const buf = new Float32Array(N * 2);
  for (let i = 0; i < N; i++) {
    buf[i * 2] = world.x[i];
    buf[i * 2 + 1] = world.y[i];
  }
  for (const s of sockets) if (s.readyState === 1) s.send(buf);
}, DT * 1000);

Deno.serve({ port: 8051 }, async (req) => {
  const url = new URL(req.url);
  if (url.pathname === "/ws") {
    const { socket, response } = Deno.upgradeWebSocket(req);
    socket.onopen = () => sockets.add(socket);
    socket.onclose = () => sockets.delete(socket);
    socket.onmessage = (e) => clicks.push(JSON.parse(e.data));
    return response;
  }
  const file = url.pathname === "/" ? "/index.html" : url.pathname;
  if (file !== "/index.html" && file !== "/sim.js") {
    return new Response("not found", { status: 404 });
  }
  const type = file.endsWith(".js") ? "text/javascript" : "text/html";
  return new Response(await Deno.readFile("." + file), {
    headers: { "content-type": type + "; charset=utf-8" },
  });
});

// うたふの Service Worker。ホーム画面に入れたあと、圏外でも画面が開くようにする。
//  - 自分のファイル(index.html・rb/・見本曲): ネットワークを先に見て、取れたら写しを更新。取れなければ写しを返す
//    (直した rb/*.rb がすぐ届く。圏外のときだけ写しが働く)
//  - jsDelivr の ruby.wasm(31MB・バージョン固定で不変): 写しがあればそれを返す。インストール時に先に取っておく
//  - /api/・YouTube・LRCLIB は触らない(動画と同期歌詞の検索は、どのみち回線がないと使えない)
// 配信先のフォルダ名は後で変わる(72 → 72_<名前>)ので、パスは全部 sw.js からの相対で書く。
const SHELL = "utafu-shell-v1";
const CDN_CACHE = "utafu-cdn-v1";
const CDN = "https://cdn.jsdelivr.net/npm/@ruby/4.0-wasm-wasi@2.10.1/dist/";
const FILES = [
  "./", "index.html", "manifest.webmanifest", "samples/index.json",
  "rb/model.rb", "rb/timing_captions.rb", "rb/view.rb", "rb/main.rb",
  "icons/icon-192.png", "icons/icon-512.png", "icons/apple-touch-icon.png",
];

self.addEventListener("install", e => {
  e.waitUntil((async () => {
    const shell = await caches.open(SHELL);
    await shell.addAll(FILES.map(f => new Request(f, { cache: "reload" })));
    // wasm は大きいので、取れなくてもインストールは通す(初回起動の fetch が写しを作る)
    try {
      const cdn = await caches.open(CDN_CACHE);
      await Promise.all(["browser.umd.js", "ruby+stdlib.wasm"].map(async f => {
        if (!(await cdn.match(CDN + f))) await cdn.add(CDN + f);
      }));
    } catch (err) { console.warn("[utafu sw] wasm を先取りできませんでした", err); }
    await self.skipWaiting();
  })());
});

self.addEventListener("activate", e => {
  e.waitUntil((async () => {
    for (const k of await caches.keys()) if (k !== SHELL && k !== CDN_CACHE) await caches.delete(k);
    await self.clients.claim();
  })());
});

self.addEventListener("fetch", e => {
  const req = e.request;
  if (req.method !== "GET") return;
  const url = new URL(req.url);
  if (url.origin === location.origin) {
    if (url.pathname.includes("/api/")) return;
    e.respondWith(networkFirst(req));
  } else if (req.url.startsWith(CDN)) {
    e.respondWith(cacheFirst(req));
  }
});

async function networkFirst(req) {
  const cache = await caches.open(SHELL);
  try {
    const res = await fetch(req);
    if (res.ok) cache.put(req, res.clone());
    return res;
  } catch (err) {
    const hit = await cache.match(req, { ignoreSearch: true });
    if (hit) return hit;
    if (req.mode === "navigate") { const home = await cache.match("index.html"); if (home) return home; }
    throw err;
  }
}

async function cacheFirst(req) {
  const cache = await caches.open(CDN_CACHE);
  const hit = await cache.match(req.url);
  if (hit) return hit;
  const res = await fetch(req);
  if (res.ok) cache.put(req.url, res.clone());
  return res;
}

// ゲートの見た目(テーマ)。選んだものは storage.local の "theme"。
// gate.html の .page に data-theme を付けるだけ(色や形は themes/*.css)。Gleam の外にある。
//
// 画面のちらつきを避けるため、前回の選択を localStorage にも写しておき、同期で先に当てる。
// 本物(storage.local)が違っていたら写しを直してページを読み直す(絵の拡大率がテーマごとに違うため)。
// ?theme=c のように URL で指すと、保存せずにそのテーマで見られる(開発・見本用)。
(() => {
  const THEMES = [
    { id: 'a', name: '夜の窓辺', note: '月明かりとガラスのカード。チャットの吹き出しと入力欄' },
    { id: 'b', name: '紙とインク', note: '紙の机の上。付箋のセリフと、罫線の手帳' },
    { id: 'c', name: 'ピクセルの小部屋', note: '部屋の絵と段付きの会話窓。娘のドットと質感を揃える' },
    { id: 'd', name: '夕景タイポ', note: '夕日の空と大きな細字。終わったあとの静かな画面' },
    { id: 'e', name: '石壁の午後', note: '石積みの壁と段差、クリーム色の地。水色のカーディガンと紺の色で揃えた角張った窓' },
    { id: 'f', name: '壁に寄りかかる', note: '石壁に肩を預けた娘(raf01 の左)。角の丸い紙のカード' },
  ];
  const IDS = THEMES.map((t) => t.id);
  const MIRROR = 'gate_theme';
  const ok = (v) => (IDS.includes(v) ? v : null);

  const api = {
    THEMES,
    mirror: () => ok(localStorage.getItem(MIRROR)),
    save(id) {
      localStorage.setItem(MIRROR, id);
      if (typeof chrome !== 'undefined' && chrome.storage) chrome.storage.local.set({ theme: id });
    },
  };
  window.GateTheme = api;

  const page = document.getElementById('page');
  if (!page) return;
  const forced = ok(new URLSearchParams(location.search).get('theme'));
  page.dataset.theme = forced || api.mirror() || 'a';
  if (forced || typeof chrome === 'undefined' || !chrome.storage) return;

  // 本物と食い違ったら読み直す(別タブの設定ページで変えたときも同じ)
  const follow = (id) => {
    if (!ok(id) || id === page.dataset.theme) return;
    localStorage.setItem(MIRROR, id);
    location.reload();
  };
  chrome.storage.local.get('theme', (r) => follow(r && r.theme));
  chrome.storage.onChanged.addListener((ch, area) => {
    if (area === 'local' && ch.theme) follow(ch.theme.newValue);
  });
})();

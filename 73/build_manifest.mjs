// manifest.json を書き出す。使い方: node build_manifest.mjs chrome|firefox|test
//   test = Chrome 用に、自動確認の偽ドメイン(fake-x.test)の権限を足したもの。配布しない
const kind = process.argv[2];
const sites = ["x.com", "twitter.com"];
const hosts = sites.flatMap((d) => [`*://${d}/*`, `*://*.${d}/*`]);
if (kind === "test") hosts.push("*://fake-x.test/*");

const manifest = {
  manifest_version: 3,
  name: kind === "test" ? "X ゲート (test)" : "X ゲート",
  version: "0.1.0",
  description: "x.com の入口にゲートを挟む。目的と分数を答えると入れ、時間が切れたら30分入れない。",
  // tabs 権限は要らない(host_permissions があれば対象タブの URL は読める)
  permissions: ["declarativeNetRequest", "storage", "alarms", "webNavigation"],
  host_permissions: hosts,
  action: { default_title: "X ゲート" },
  // ゲートの見た目を選ぶページ(拡張の「オプション」から、またはゲートの「見た目を変える」から開く)
  options_ui: { page: "options.html", open_in_tab: true },
  // DNR の redirect の行き先になる。別のサイトから x.com へのリンクを踏んだときも通れるよう全体に開く
  web_accessible_resources: [{ resources: ["gate.html"], matches: ["<all_urls>"] }],
};

if (kind === "firefox") {
  manifest.background = { scripts: ["background.js"], type: "module" };
  manifest.browser_specific_settings = {
    gecko: {
      id: "x-gate@hundred-challenge.local",
      strict_min_version: "140.0",
      // 何も外へ送らない(状態は storage.local だけ)。Firefox 140+ が見る宣言
      data_collection_permissions: { required: ["none"] },
    },
  };
} else {
  manifest.background = { service_worker: "background.js", type: "module" };
}

process.stdout.write(JSON.stringify(manifest, null, 2) + "\n");

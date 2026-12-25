// 本棚ページ。DB(books.sqlite)を sql.js でブラウザに載せ、queries.sql の問いを流す。
import { renderTda } from "./tda_view.js";

const $ = (id) => document.getElementById(id);
const esc = (s) => String(s ?? "").replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c]));

// 類(分類番号の1桁目) → 名前と色
const CLASSES = {
  0: ["総記・情報", "#7d8fa6"], 1: ["哲学", "#a78bb5"], 2: ["歴史", "#c49a5a"],
  3: ["社会科学", "#6aa0a0"], 4: ["自然科学", "#c0583a"], 5: ["技術・工学", "#5b87c5"],
  7: ["芸術", "#d68aa0"], 8: ["言語", "#8aa75c"], 9: ["文学", "#e0a93a"],
};

let db;

/** queries.sql を `-- name: id | 見出し` で区切って [{id, label, sql, mine}] にする */
function parseQueries(text) {
  const out = [];
  let cur = null;
  for (const line of text.split("\n")) {
    const m = line.match(/^-- name:\s*(\S+)\s*\|\s*(.*)$/);
    if (m) { cur = { id: m[1], label: m[2], lines: [] }; out.push(cur); continue; }
    if (cur) cur.lines.push(line);
  }
  return out.map((q) => ({ id: q.id, label: q.label, sql: q.lines.join("\n").trim(), mine: q.label.startsWith("★") }));
}

function run(sql) {
  const res = db.exec(sql);               // 文が複数でも最後の結果を返す
  return res.length ? res[res.length - 1] : null;
}

function table(r) {
  if (!r) return "<p class='tip'>結果なし(まだ SQL が書かれていないか、行が0件)</p>";
  const head = r.columns.map((c) => `<th>${esc(c)}</th>`).join("");
  const rows = r.values.map((v) => `<tr>${v.map((x) => `<td>${esc(x)}</td>`).join("")}</tr>`).join("");
  return `<table><thead><tr>${head}</tr></thead><tbody>${rows}</tbody></table>`;
}

function setupShelf() {
  const r = run(`SELECT l.no, b.title, l.volume, l.loaned_on, substr(l.ndc,1,1) AS cls
                 FROM loans l JOIN books b USING (book_id) ORDER BY l.loaned_on, l.no`);
  const shelf = $("shelf");
  r.values.forEach(([no, title, vol, day, cls]) => {
    const d = document.createElement("div");
    d.className = "spine";
    d.style.background = (CLASSES[cls] || ["", "#999"])[1];
    d.style.height = 70 + ((no * 37) % 40) + "px";     // 高さは見た目だけ(No から決まる)
    d.dataset.t = `${day}  ${title}${vol ? "(" + vol + ")" : ""}`;
    shelf.appendChild(d);
  });
  shelf.addEventListener("pointerover", (e) => {
    const s = e.target.closest(".spine");
    if (s) $("tip").textContent = s.dataset.t;
  });
  $("legend").innerHTML = Object.values(CLASSES)
    .map(([n, c]) => `<span><i style="background:${c}"></i>${n}</span>`).join("");
  shelf.scrollLeft = shelf.scrollWidth;                   // 新しい本(右)から見せる
}

function setupLab(queries) {
  const list = $("qlist");
  const show = (q, btn) => {
    list.querySelectorAll("button").forEach((b) => b.classList.toggle("on", b === btn));
    $("sql").value = q.sql;
    exec();
  };
  queries.filter((q) => q.id !== "intro").forEach((q) => {
    const b = document.createElement("button");
    b.textContent = q.label;
    if (q.mine) b.className = "mine";
    b.onclick = () => show(q, b);
    list.appendChild(b);
  });
  const exec = () => {
    const msg = $("msg");
    try {
      const t0 = performance.now();
      const r = run($("sql").value);
      $("result").innerHTML = table(r);
      msg.className = "";
      msg.textContent = r ? `${r.values.length} 行 / ${(performance.now() - t0).toFixed(1)} ms` : "";
    } catch (e) {
      msg.className = "err";
      msg.textContent = e.message;
    }
  };
  $("run").onclick = exec;
  $("sql").addEventListener("keydown", (e) => { if ((e.metaKey || e.ctrlKey) && e.key === "Enter") exec(); });
  list.querySelector("button").click();
}

async function main() {
  const SQL = await initSqlJs({ locateFile: (f) => "vendor/" + f });
  const [buf, qtext] = await Promise.all([
    fetch("books.sqlite").then((r) => r.arrayBuffer()),
    fetch("queries.sql").then((r) => r.text()),
  ]);
  db = new SQL.Database(new Uint8Array(buf));
  const queries = parseQueries(qtext);

  const intro = queries.find((q) => q.id === "intro");
  $("intro").innerHTML = run(intro.sql).values.map(([s]) => `<p>${esc(s)}</p>`).join("");
  const [mn, mx] = run("SELECT min(loaned_on), max(loaned_on) FROM loans").values[0];
  $("range").textContent = `${mn} 〜 ${mx}`;
  $("schema").textContent = run("SELECT group_concat(sql, char(10)||char(10)) FROM sqlite_master WHERE sql IS NOT NULL").values[0][0];

  setupShelf();
  setupLab(queries);
  renderTda($("tda"));
}

main().catch((e) => { $("intro").textContent = "読み込みに失敗: " + e.message; console.error(e); });

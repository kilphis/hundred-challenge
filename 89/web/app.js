// 二人羽織の作文(ブラウザ版)。状態と規則はサーバー(story.py)が持ち、ここは見せて操作を送るだけ。
const $ = (id) => document.getElementById(id);
let S = null;            // サーバーの view
let editing = null;      // 書き換え中の案番号(1-4)。null なら書き換えていない
let armed = false;       // e を押して番号待ち
let es = null;           // 生成の EventSource
let partial = ["", "", ""];
let genStart = 0, slowTimer = null;

async function call(name, body = {}) {
  const r = await fetch("/api/" + name, { method: "POST", headers: { "Content-Type": "application/json" },
    body: JSON.stringify(body) });
  S = await r.json();
  afterState();
}

function afterState() {
  render();
  if (S.state === "gen" && !es) startGen();
}

function startGen() {
  partial = ["", "", ""];
  genStart = Date.now();
  es = new EventSource("/api/gen");
  es.addEventListener("partial", (e) => {
    const d = JSON.parse(e.data);
    partial[d.i] = d.text;
    renderCands();
  });
  es.addEventListener("done", (e) => { stopGen(); S = JSON.parse(e.data); afterState(); });
  es.onerror = async () => {                      // 切れたら状態を取り直す
    stopGen();
    S = await (await fetch("/api/state")).json();
    afterState();
  };
  clearInterval(slowTimer);
  slowTimer = setInterval(() => {
    $("slow").hidden = !(S && S.state === "gen" && Date.now() - genStart > S.slow_seconds * 1000);
    if (!$("slow").hidden) $("slow").textContent = S.slow_hint;
  }, 1000);
}

function stopGen() {
  if (es) es.close();
  es = null;
  clearInterval(slowTimer);
  $("slow").hidden = true;
}

// ---------- 画面 ----------
function render() {
  const s = S, st = s.stats;
  $("model").textContent = s.model;
  $("pane-title").textContent = s.pane;
  $("turn").textContent = `ターン ${s.turns.length}`;
  const mode = $("mode");
  if (mode.options.length !== s.modes.length)
    mode.replaceChildren(...s.modes.map((m) => new Option(m.label, m.key)));
  mode.value = s.mode;
  mode.disabled = s.mode_locked;
  $("foresight").checked = s.foresight;
  $("foresight").disabled = s.state !== "write";
  const pct = Math.round(st.user_ratio * 100);
  $("ratio-user").style.width = (s.turns.length ? pct : 0) + "%";
  $("ratio-text").textContent = s.turns.length ? `あなた ${pct}% / AI ${100 - pct}%` : "あなた / AI";

  const box = $("story");
  box.replaceChildren(...s.turns.map((t) => {
    const sp = document.createElement("span");
    sp.className = "t-" + t.author + (t.edited ? " edited" : "");
    sp.textContent = t.text;
    sp.title = t.author === "user" ? (t.edited ? "あなた(書き換え)" : "あなた") : "AI";
    return sp;
  }));
  if (!s.turns.length) { const p = document.createElement("span"); p.className = "t-pending"; p.textContent = "(ここに書き出しの一文)"; box.append(p); }
  box.scrollTop = box.scrollHeight;

  renderCands();
  renderInput();
  $("notice").textContent = s.notice;
  $("cancel").hidden = !(s.state === "gen" || editing !== null);
  $("undo").disabled = !s.can_undo;
  $("hint").textContent = ({
    write: "Enter:確定  ※自分の文を書くと案が出ます",
    foresight: "Enter:自分案を確定",
    gen: "生成中  Esc:中止",
    pick: "1-3:案を選ぶ  4:自分案  e→番号:書き換え",
  })[s.state] + (editing !== null ? "  /  書き換えて Enter で採用" : "");
}

function card(num, label, text, cls, extra) {
  const d = document.createElement("div");
  d.className = "card " + cls;
  d.innerHTML = `<span class="num"></span><span class="lab"></span><span class="body"></span>`;
  d.querySelector(".num").textContent = num;
  d.querySelector(".lab").textContent = label;
  const b = d.querySelector(".body");
  b.textContent = text;
  if (extra && extra.stream) b.classList.add("stream");
  return d;
}

function renderCands() {
  const s = S, box = $("cands");
  $("locked").textContent = "";
  if (s.state === "gen") {
    box.replaceChildren(...s.directions.map((d, i) =>
      card(i + 1, d.label, partial[i] || "…", "gen", { stream: true })));
    return;
  }
  if (s.state !== "pick") {
    box.replaceChildren();
    $("locked").textContent = s.state === "foresight" ? s.foresight_prompt : s.lock_hint;
    return;
  }
  const cards = s.candidates.map((c, i) => {
    const d = card(i + 1, c.label, c.text || "(この案は出ませんでした)", c.text ? "ready" : "empty");
    if (c.text) wireCard(d, i + 1);
    return d;
  });
  if (s.own) { const d = card(4, s.own_label, s.own, "ready own"); wireCard(d, 4); cards.push(d); }
  box.replaceChildren(...cards);
}

function wireCard(d, i) {
  d.onclick = (e) => { if (e.target.tagName !== "BUTTON") choose(i); };
  const b = document.createElement("button");
  b.className = "ghost"; b.textContent = "書き換え";
  b.onclick = () => startEdit(i);
  d.append(b);
}

function renderInput() {
  const s = S, inp = $("input");
  const active = s.state === "write" || s.state === "foresight" || editing !== null;
  inp.disabled = !active;
  $("submit").disabled = !active;
  $("input-label").textContent = editing !== null ? `書き換え(案${editing})` :
    s.state === "foresight" ? "先書き(自分案)" : "あなたの文";
  updateNeed();
  if (active) inp.focus();
}

function updateNeed() {
  const n = Math.max(0, S.min_chars - $("input").value.trim().length);
  $("need").textContent = editing === null && n && !$("input").disabled ? S.need_hint.replace("{n}", n) : "";
}

// ---------- 操作 ----------
async function submit() {
  const inp = $("input"), text = inp.value;
  if (inp.disabled) return;
  if (editing !== null) {
    const i = editing; editing = null; inp.value = "";
    return call("pick", { i, edited: text });
  }
  await call("submit", { text });
  if (!S.notice) inp.value = "";
  renderInput();
}

function choose(i) {
  if (S.state !== "pick") return;
  const base = i === 4 ? S.own : (S.candidates[i - 1] || {}).text;
  if (!base) return;
  armed = false;
  call("pick", { i });
}

function startEdit(i) {
  const base = i === 4 ? S.own : (S.candidates[i - 1] || {}).text;
  if (!base) return;
  armed = false; editing = i;
  renderInput();
  $("input").value = base;
  updateNeed();
  render();
  $("input").focus();
}

async function cancel() {
  if (editing !== null) { editing = null; $("input").value = ""; return render(); }
  if (S.state === "gen") { stopGen(); await call("cancel"); }
}

async function undo() {
  stopGen(); editing = null; $("input").value = "";
  await call("undo");
}

function finish() {
  stopGen();
  const st = S.stats;
  $("summary-body").innerHTML = `<table>
    <tr><td>あなた</td><td>${st.user_chars} 字</td><td>${Math.round(st.user_ratio * 100)}%</td></tr>
    <tr><td>AI</td><td>${st.ai_chars} 字</td><td>${S.turns.length ? 100 - Math.round(st.user_ratio * 100) : 0}%</td></tr></table>
    <div class="dim">AI 案を採用 ${st.ai_picked} 回 / 書き換え ${st.ai_edited} 回 / 自分案を選んだ ${st.own_picked} 回</div>
    <div class="dim">物語は stories/ に保存済みです</div>`;
  call("cancel").then(() => $("summary").showModal());
}

// ---------- 配線 ----------
$("input").addEventListener("keydown", (e) => {
  if (e.key === "Enter" && !e.isComposing && e.keyCode !== 229) { e.preventDefault(); submit(); }
});
$("input").addEventListener("input", updateNeed);
$("submit").onclick = submit;
$("cancel").onclick = cancel;
$("undo").onclick = undo;
$("finish").onclick = finish;
$("mode").onchange = (e) => call("mode", { mode: e.target.value });
$("foresight").onchange = () => call("foresight");
$("theme").onclick = () => {
  const r = document.documentElement;
  r.dataset.theme = r.dataset.theme === "dark" ? "" : "dark";
  localStorage.setItem("theme", r.dataset.theme);
};
$("back").onclick = () => $("summary").close();
$("again").onclick = () => { $("summary").close(); call("new"); };
document.documentElement.dataset.theme = localStorage.getItem("theme") || "";

document.addEventListener("keydown", (e) => {
  if (e.key === "Escape") { if (!$("summary").open) cancel(); return; }
  if (!S || e.target.tagName === "INPUT" || e.target.tagName === "SELECT" || $("summary").open) return;
  if (e.key === "z" && (e.ctrlKey || e.metaKey)) { e.preventDefault(); undo(); }
  else if (S.state === "pick" && /^[1-4]$/.test(e.key)) { armed ? startEdit(+e.key) : choose(+e.key); }
  else if (S.state === "pick" && e.key === "e") { armed = true; $("notice").textContent = "どの案を書き換えますか? 番号キーを押してください"; }
});

fetch("/api/state").then((r) => r.json()).then((v) => { S = v; afterState(); });

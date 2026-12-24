// 調整する数値はここ
const RULES = {
  questions: 10,
  choices: 4,
  // 見せる向き。[横に回す角度(最初の向きからの差), 真上からの傾き]。後ろほど分かりやすい
  views: [[0, 2], [0, 40], [60, 72], [150, 80]],
};

const $ = (id) => document.getElementById(id);
const ALL = window.QUESTIONS || [];
let order = [], index = 0, score = 0, results = [];
let q, viewer, step, points, base, done;

const shuffle = (a) => {
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [a[i], a[j]] = [a[j], a[i]];
  }
  return a;
};

function start() {
  if (ALL.length < RULES.choices) {
    $("stage").innerHTML = '<p class="empty">モデルがまだありません。<br><code>uv run make_models.py</code> を実行してください。</p>';
    $("panel").hidden = true;
    return;
  }
  order = shuffle([...ALL]).slice(0, RULES.questions);
  index = 0; score = 0; results = [];
  ask();
}

function orbit(i) {
  const [turn, tilt] = RULES.views[i];
  return `${base + turn}deg ${tilt}deg 105%`;
}

function ask() {
  q = order[index];
  step = 0; done = false;
  points = RULES.views.length;
  base = Math.floor(Math.random() * 360);

  // 問題ごとに作り直す(前のモデルが一瞬見えないように、最初から影にしておく)
  viewer = document.createElement("model-viewer");
  viewer.className = "shadow";
  viewer.setAttribute("alt", "3Dモデルの影");
  viewer.setAttribute("min-camera-orbit", "auto 0deg auto");
  viewer.setAttribute("max-camera-orbit", "auto 180deg auto");
  viewer.setAttribute("camera-orbit", orbit(0));
  viewer.setAttribute("interaction-prompt", "none");
  viewer.addEventListener("load", () => { viewer.jumpCameraToGoal(); setEnabled(true); });
  viewer.addEventListener("error", () => {
    $("message").textContent = "モデルを読み込めませんでした。次の問題に進んでください。";
    $("next").hidden = false;
  });
  viewer.src = q.src;
  $("stage").replaceChildren(viewer);

  const others = shuffle([...new Set(ALL.map((x) => x.answer))].filter((a) => a !== q.answer));
  const labels = shuffle([q.answer, ...others.slice(0, RULES.choices - 1)]);
  $("choices").replaceChildren(...labels.map((label, i) => {
    const b = document.createElement("button");
    b.type = "button";
    b.textContent = `${i + 1}. ${label}`;
    b.dataset.label = label;
    b.onclick = () => guess(b);
    return b;
  }));
  $("message").textContent = "この影は何でしょう?";
  $("credit").textContent = "";
  $("turn").hidden = false;
  $("next").hidden = true;
  setEnabled(false);
  showStatus();
}

function setEnabled(on) {
  for (const b of $("choices").children) b.disabled = !on || done || b.classList.contains("wrong");
  $("turn").disabled = !on || done || step >= RULES.views.length - 1;
}

function showStatus() {
  const left = done ? "" : ` ・ いま当てると ${points} 点`;
  $("status").textContent = `${index + 1} / ${order.length} 問 ・ ${score} 点${left}`;
}

function turn() {
  if (done || $("turn").disabled) return;
  step++;
  points = Math.max(points - 1, 1);
  viewer.cameraOrbit = orbit(step);
  setEnabled(true);
  showStatus();
}

function guess(button) {
  if (done || button.disabled) return;
  if (button.dataset.label === q.answer) return finish(true);
  button.classList.add("wrong");
  button.disabled = true;
  points--;
  if (points <= 0) return finish(false);
  $("message").textContent = "ちがうようです。";
  if (step < RULES.views.length - 1) viewer.cameraOrbit = orbit(++step);
  setEnabled(true);
  showStatus();
}

function finish(correct) {
  done = true;
  const got = correct ? points : 0;
  score += got;
  results.push({ ...q, got });
  viewer.classList.remove("shadow");
  viewer.setAttribute("camera-controls", "");
  viewer.setAttribute("auto-rotate", "");
  viewer.cameraOrbit = `${base}deg 72deg 105%`;
  for (const b of $("choices").children) {
    if (b.dataset.label === q.answer) b.classList.add("right");
  }
  $("message").textContent = correct ? `正解! +${got} 点` : `正解は「${q.answer}」でした。`;
  $("credit").replaceChildren(...creditNodes(q));
  $("turn").hidden = true;
  $("next").textContent = index + 1 < order.length ? "次へ" : "結果を見る";
  $("next").hidden = false;
  setEnabled(false);
  showStatus();
}

// CC BY の表示: 作品名(元のページ)・作者・ライセンス。テクスチャを縮めているので改変も書く
function creditNodes(m) {
  if (!m.url) return ["コードで組んだ自作モデル"];
  const link = (text, href) => {
    const a = document.createElement("a");
    a.textContent = text; a.href = href; a.target = "_blank"; a.rel = "noopener";
    return a;
  };
  return [link(m.name, m.url), " / ", link(m.author, m.authorUrl), ` / ${m.license}(テクスチャを縮小)`];
}

function next() {
  if ($("next").hidden) return;
  if (!done) { results.push({ ...q, got: 0 }); }  // 読み込めなかった問題
  if (++index < order.length) return ask();

  $("stage").innerHTML = `<div class="total"><strong>${score}</strong> / ${order.length * RULES.views.length} 点</div>`;
  const list = document.createElement("ul");
  list.append(...results.map((r) => {
    const li = document.createElement("li");
    li.append(`${r.answer} ${r.got}点`, ...(r.url ? [" — ", ...creditNodes(r)] : []));
    return li;
  }));
  $("message").textContent = "使ったモデル";
  $("choices").replaceChildren(list);
  $("credit").textContent = "";
  $("turn").hidden = true;
  $("next").textContent = "もう一度";
  $("next").onclick = () => { $("next").onclick = next; start(); };
  $("status").textContent = "";
}

$("turn").onclick = turn;
$("next").onclick = next;
addEventListener("keydown", (e) => {
  const b = $("choices").children[Number(e.key) - 1];
  if (b && b.tagName === "BUTTON") guess(b);
  else if (e.key === "r") turn();
  else if (e.key === "Enter" && e.target.tagName !== "BUTTON") $("next").click();
});
start();

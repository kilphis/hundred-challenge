"""transitions.html が、いまのコード(room.go・web/)とずれていないかを調べる(読むだけ。何も書き換えない)。

使い方(日のフォルダで): uv run --no-project tools/check_transitions.py
  0 件なら「ずれなし」。あれば1行ずつ出して終了コード1。

調べるのは骨格だけ。「起きること」「条件」の文章がコードと合っているかは見られない。
  1. 画面(web/*.js)が送るメッセージを、サーバー(room.go の handle)が受けているか
  2. handle が受けるメッセージが、推移図(EDGES)・休止中の欄・EXTRA のどれかに載っているか
  3. EDGES の「誰が(ホスト専用か)」「どの段階から」「どの段階へ」が handle の中身と合うか
  4. ボタンの id(shoot_screens.py の TARGETS)が web/ に実在するか、EDGES の key が TARGETS にあるか
  5. スクショ(shots/flow)が web/ の最新の変更より古くないか
"""
import ast
import re
import sys
from pathlib import Path

DAY = Path(__file__).resolve().parent.parent
HTML = (DAY / "transitions.html").read_text()
ROOM = (DAY / "room.go").read_text()
WEB = sorted((DAY / "web").glob("*.js")) + [DAY / "web" / "index.html", DAY / "web" / "style.css"]

# 推移ではない操作(画面は変わらない)。SCREENS にあるものだけ書く
EXTRA = {"eat": "SCREENS の grill「網の肉をつかんで自分の取り皿へ」", "put": "SCREENS の grill「大皿の肉をつかんで網へ」",
         "order": "SCREENS の grill「注文メニュー」", "addbot": "ロビーの「+ ボットを足す」(画面は変わらない)", "rmbot": "ロビーの参加者の「×」(画面は変わらない)"}
# 推移図のノード → サーバーの段階
PHASE = {"lobby": "lobby", "grill": "grill"}

problems = []
def bad(msg): problems.append(msg)

# ---- room.go: handle の case を切り出す ----
m = re.search(r"func \(r \*Room\) handle\(.*?\n}\n", ROOM, re.S)
if not m:
    sys.exit("room.go に handle が見つからない(この検査を直す)")
body = m.group(0)
cases = {}  # メッセージ名 → {host, phases(検査される段階), assigned(代入される段階)}
parts = re.split(r"\n\tcase ", body)[1:]
for p in parts:
    head, _, rest = p.partition(":")
    names = re.findall(r'"(\w+)"', head)
    info = {
        "host": "!host" in rest,
        "phases": set(re.findall(r'r\.Phase != "(\w+)"', rest)),
        "assigned": set(re.findall(r'r\.Phase = "(\w+)"', rest)),
    }
    for n in names:
        cases[n] = info

# ---- transitions.html: EDGES と休止中の欄 ----
em = re.search(r"const EDGES = \[(.*?)\n\]\n", HTML, re.S)
edges = []
for chunk in re.split(r"\{\s*n:\s*", em.group(1))[1:]:
    g = lambda k: (re.search(rf'\b{k}:\s*"([^"]*)"', chunk) or [None, None])[1]
    edges.append({"n": chunk.split(",")[0].strip(), "from": g("from"), "to": g("to"),
                  "who": g("who"), "key": g("key"), "send": g("send"), "btn": g("btn")})
pm = re.search(r'<div class="paused">(.*?)</div>', HTML, re.S)
paused = set(re.findall(r"<code>(\w+)</code>", pm.group(1))) if pm else set()
edge_sends = {e["send"] for e in edges if e["send"] and re.fullmatch(r"[a-z]+", e["send"])}

# 1. 画面が送る → サーバーが受ける
for f in (DAY / "web").glob("*.js"):
    for t in sorted(set(re.findall(r'send\(\{\s*t:\s*"(\w+)"', f.read_text()))):
        if t not in cases:
            bad(f"{f.name} が送る「{t}」を room.go の handle が受けていない")

# 2. サーバーが受ける → 推移図に載っている
for t in cases:
    if t not in edge_sends | paused | set(EXTRA):
        bad(f"handle の「{t}」が推移図(EDGES・休止中の欄)に無い")

# 3. EDGES と handle の中身
for e in edges:
    t = e["send"]
    if not t or t not in cases:
        continue
    c, tag = cases[t], f"推移{e['n']}「{e['btn']}」"
    if c["host"] != (e["who"] == "host"):
        bad(f"{tag}: who={e['who']} だが handle は {'ホスト専用' if c['host'] else '全員可'}")
    src = PHASE.get(e["from"])
    if src and c["phases"] and src not in c["phases"]:
        bad(f"{tag}: from={e['from']} だが handle が許す段階は {sorted(c['phases'])}")
    dst = PHASE.get(e["to"])
    if dst and c["assigned"] and dst not in c["assigned"] and e["from"] != e["to"]:
        bad(f"{tag}: to={e['to']} だが handle が代入する段階は {sorted(c['assigned'])}")

# 4. ボタン
sm = re.search(r"^TARGETS = (\{.*?^\})", (DAY / "tools" / "shoot_screens.py").read_text(), re.S | re.M)
targets = ast.literal_eval(sm.group(1))
webtext = "\n".join(f.read_text() for f in WEB)
for screen, ks in targets.items():
    for k, sel in ks.items():
        mm = re.fullmatch(r"#(\w+)", sel)
        if mm and not re.search(rf'id=\\?"{mm.group(1)}\\?"', webtext):
            bad(f"TARGETS {screen}.{k} の {sel} が web/ に無い")
for e in edges:
    if not e["key"]:
        continue
    screens = [e["from"]] if e["from"] in targets else (["lobby", "grill"] if e["from"] == "*" else [])
    if not any(e["key"] in targets[s] for s in screens):
        bad(f"推移{e['n']}「{e['btn']}」の key={e['key']} が TARGETS({screens})に無い")

# 5. スクショの古さ
shots = DAY / "shots" / "flow" / "shots.js"
if not shots.exists():
    bad("shots/flow/shots.js が無い。uv run tools/shoot_screens.py")
else:
    newest = max(WEB, key=lambda f: f.stat().st_mtime)
    if newest.stat().st_mtime > shots.stat().st_mtime:
        bad(f"スクショが web/{newest.name} より古い。uv run tools/shoot_screens.py")

if problems:
    print(f"ずれ {len(problems)} 件:")
    for p in problems:
        print(" -", p)
    sys.exit(1)
print(f"ずれなし(推移 {len(edges)} 件・handle {len(cases)} 種を確認)")

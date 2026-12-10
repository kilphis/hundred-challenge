#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# ///
"""下書きを閲覧・指摘するローカルページ。`uv run _sns/review.py` → http://localhost:8765
指摘は drafts/<日>/feedback.md に保存される。文面の直接編集もできる(post.json に保存)。"""
import json, pathlib, html
from http.server import BaseHTTPRequestHandler, HTTPServer
DR = pathlib.Path(__file__).parent / "drafts"
LIM = {"x": 140, "bluesky": 300}
PAGE = """<!doctype html><meta charset=utf-8><meta name=viewport content="width=device-width,initial-scale=1">
<title>SNS下書きレビュー</title><style>
:root{--bg:#f6f5f2;--fg:#1d1d1f;--card:#fff;--line:#ddd;--ac:#2a6fdb}
@media(prefers-color-scheme:dark){:root{--bg:#161618;--fg:#eee;--card:#222226;--line:#3a3a40;--ac:#6aa3ff}}
body{margin:0;background:var(--bg);color:var(--fg);font:15px/1.7 -apple-system,sans-serif}
main{max-width:860px;margin:0 auto;padding:16px}
h1{font-size:20px}h2{font-size:17px;margin:32px 0 8px;border-bottom:2px solid var(--ac)}
.c{background:var(--card);border:1px solid var(--line);border-radius:10px;padding:12px 14px;margin:10px 0}
.t{font-weight:600;display:flex;justify-content:space-between}.n{font-weight:400;opacity:.6;font-size:13px}.over{color:#d33;opacity:1}
pre{white-space:pre-wrap;margin:6px 0;font:inherit}
textarea{width:100%;box-sizing:border-box;font:inherit;background:var(--bg);color:var(--fg);border:1px solid var(--line);border-radius:6px;padding:6px}
button{background:var(--ac);color:#fff;border:0;border-radius:6px;padding:4px 12px;cursor:pointer}
.st{font-size:12px;opacity:.6}</style><main><h1>SNS下書きレビュー</h1>
<p class=st>文面は直接直せる(「文面を保存」)。「指摘」は私(Claude)への修正依頼として feedback.md に溜まる。</p><div id=root></div></main>
<script>
const LIM={x:140,bluesky:300};
async function load(){const r=await (await fetch('/api')).json();const root=document.getElementById('root');root.innerHTML='';
for(const [day,p] of Object.entries(r)){const h=document.createElement('h2');h.textContent='day '+day+(p.approved.length?'  承認: '+p.approved.join(','):'');root.append(h);
const T=p.texts;const items=[['x',T.x],['bluesky',T.bluesky],['youtube タイトル',T.youtube.title],['youtube 説明',T.youtube.description],['zenn タイトル',T.zenn.title],['zenn 本文',T.zenn.body]];
for(const [k,v] of items){const key=k.split(' ')[0];const c=document.createElement('div');c.className='c';
const len=[...v].length,lim=LIM[k];
c.innerHTML=`<div class=t><span>${k}</span><span class="n ${lim&&len>lim?'over':''}">${len}字${lim?' / '+lim:''}</span></div>`;
const ta=document.createElement('textarea');ta.rows=Math.min(14,Math.max(2,v.split('\\n').length+1));ta.value=v;c.append(ta);
const sv=document.createElement('button');sv.textContent='文面を保存';sv.onclick=async()=>{await fetch('/api/text',{method:'POST',body:JSON.stringify({day,k,v:ta.value})});sv.textContent='保存した'};
const fb=document.createElement('textarea');fb.rows=2;fb.placeholder='指摘(例: もっと短く / 「嬉しい」を残して)';fb.style.marginTop='8px';
const sf=document.createElement('button');sf.textContent='指摘を送る';sf.onclick=async()=>{if(!fb.value.trim())return;await fetch('/api/fb',{method:'POST',body:JSON.stringify({day,k,v:fb.value})});fb.value='';sf.textContent='送った'};
c.append(sv,' ',fb,sf);root.append(c)}}}
load()</script>"""
class H(BaseHTTPRequestHandler):
    def log_message(s,*a): pass
    def out(s,b,t="text/html; charset=utf-8"):
        b=b.encode(); s.send_response(200); s.send_header("Content-Type",t); s.send_header("Content-Length",str(len(b))); s.end_headers(); s.wfile.write(b)
    def do_GET(s):
        if s.path=="/api": s.out(json.dumps({p.parent.name:json.loads(p.read_text()) for p in sorted(DR.glob("*/post.json"))}),"application/json")
        else: s.out(PAGE)
    def do_POST(s):
        d=json.loads(s.rfile.read(int(s.headers["Content-Length"]))); day=d["day"]; f=DR/day/"post.json"
        if s.path=="/api/text":
            p=json.loads(f.read_text()); t=p["texts"]; k=d["k"]
            if k in("x","bluesky"): t[k]=d["v"]
            else:
                a,b=k.split(" "); t[a][{"タイトル":"title","説明":"description","本文":"body"}[b]]=d["v"]
            f.write_text(json.dumps(p,ensure_ascii=False,indent=2))
        else:
            with open(DR/day/"feedback.md","a") as g: g.write(f"- [{d['k']}] {d['v']}\n")
        s.out("ok")
print("http://localhost:8765"); HTTPServer(("127.0.0.1",8765),H).serve_forever()

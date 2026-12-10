#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = ["tweepy", "atproto", "google-api-python-client", "google-auth-oauthlib"]
# ///
"""100日チャレンジのSNS投稿。SPEC.md 参照。使い方: sns.py {draft,shoot,list,approve,post} ..."""
import json, os, subprocess, sys, pathlib

HC = pathlib.Path(__file__).resolve().parent.parent
DR = HC / "_sns" / "drafts"
CFG = pathlib.Path.home() / ".config/hundred_sns"
TARGETS = ["x", "bluesky", "youtube", "zenn"]

def env():
    e = {}
    f = CFG / "env"
    if f.exists():
        for l in f.read_text().splitlines():
            if "=" in l and not l.startswith("#"):
                k, v = l.split("=", 1); e[k.strip()] = v.strip()
    return e

def day_dir(d):
    m = sorted(HC.glob(f"{d}")) + sorted(HC.glob(f"{d}_*"))
    if not m: sys.exit(f"日が見つからない: {d}")
    return m[0]

def claude(prompt, cwd):
    r = subprocess.run(["claude", "-p", "--model", "sonnet", prompt], cwd=cwd, capture_output=True, text=True)
    return r.stdout.strip()

def load(d): return json.loads((DR / d / "post.json").read_text())
def save(d, p): (DR / d / "post.json").write_text(json.dumps(p, ensure_ascii=False, indent=2))

def cmd_draft(d):
    src = day_dir(d)
    ok = (src / "okimochi.md").read_text() if (src / "okimochi.md").exists() else ""
    if not any(l.split(":", 1)[-1].strip() for l in ok.splitlines() if ":" in l):
        sys.exit("okimochi.md が空。下書きは作らない")
    readme = (src / "README.md").read_text()[:3000] if (src / "README.md").exists() else ""
    out = DR / d; out.mkdir(parents=True, exist_ok=True)
    prompt = f"""次の百チャレの1日分から、SNS投稿文をJSONだけで返せ(前置き・コードフェンス禁止)。
ルール: ユーザーの言葉(okimochi)を残して短くする。盛らない・煽らない・アイデアを足さない。文末は常体。
形式: {{"x":"140字以内、ハッシュタグ #100日チャレンジ","bluesky":"300字以内","youtube":{{"title":"60字以内 #Shorts","description":"..."}},"zenn":{{"title":"...","body":"Markdown。思い/困難/学びの順。okimochiの原文を引用として含める"}}}}
--- okimochi.md ---
{ok}
--- README.md ---
{readme}"""
    raw = claude(prompt, src)
    try: texts = json.loads(raw)
    except Exception: sys.exit("文面のJSONが読めない:\n" + raw[:500])
    save(d, {"day": d, "texts": texts, "approved": [], "posted": {}})
    subprocess.run(["osascript", "-e", f'display notification "day {d} の下書きができた" with title "百チャレSNS"'])
    print(f"下書き: {out/'post.json'}")

def cmd_shoot(d):
    src = day_dir(d); out = DR / d; out.mkdir(parents=True, exist_ok=True)
    script = HC / "_sns" / "shoot" / f"{d}.sh"; script.parent.mkdir(exist_ok=True)
    if not script.exists():
        claude(f"""{src} のアプリのデモ動画を撮る zsh スクリプトを {script} に書け(実行はするな)。
条件: 出力は {out}/raw.mp4。実ウィンドウを出さずオフスクリーンで撮る。Web系は Playwright の録画、
それ以外はそのアプリの --shot 等の既存手段や screencapture。10〜30秒。既存の shot.sh があれば流用。""", src)
    subprocess.run(["zsh", str(script)], check=True)
    subprocess.run(["ffmpeg", "-y", "-i", str(out/"raw.mp4"), "-t", "58",
        "-vf", "scale=1080:1920:force_original_aspect_ratio=decrease,pad=1080:1920:(ow-iw)/2:(oh-ih)/2",
        "-c:v", "libx264", "-pix_fmt", "yuv420p", "-an", str(out/"demo.mp4")], check=True)
    print(out / "demo.mp4")

def cmd_list():
    for p in sorted(DR.glob("*/post.json")):
        j = json.loads(p.read_text())
        print(j["day"], "承認:", j["approved"], "投稿済:", list(j["posted"]))

def cmd_approve(d, targets):
    p = load(d); t = targets or TARGETS
    p["approved"] = sorted(set(p["approved"]) | set(t)); save(d, p)

def post_x(t, video, e):
    import tweepy
    a = tweepy.OAuth1UserHandler(e["X_API_KEY"], e["X_API_SECRET"], e["X_ACCESS_TOKEN"], e["X_ACCESS_SECRET"])
    media = tweepy.API(a).media_upload(str(video), media_category="tweet_video", chunked=True) if video else None
    c = tweepy.Client(consumer_key=e["X_API_KEY"], consumer_secret=e["X_API_SECRET"],
                      access_token=e["X_ACCESS_TOKEN"], access_token_secret=e["X_ACCESS_SECRET"])
    r = c.create_tweet(text=t["x"], media_ids=[media.media_id] if media else None)
    return f"https://x.com/i/status/{r.data['id']}"

def post_bsky(t, video, e):
    from atproto import Client
    c = Client(); c.login(e["BSKY_HANDLE"], e["BSKY_APP_PASSWORD"])
    r = c.send_video(text=t["bluesky"], video=video.read_bytes(), video_alt="デモ動画") if video else c.send_post(t["bluesky"])
    return r.uri

def post_youtube(t, video, e):
    from googleapiclient.discovery import build
    from googleapiclient.http import MediaFileUpload
    from google_auth_oauthlib.flow import InstalledAppFlow
    import pickle
    tok = CFG / "youtube_token.pickle"
    if tok.exists(): cred = pickle.loads(tok.read_bytes())
    else:
        cred = InstalledAppFlow.from_client_secrets_file(str(CFG / "youtube_client.json"),
            ["https://www.googleapis.com/auth/youtube.upload"]).run_local_server(port=0)
        tok.write_bytes(pickle.dumps(cred))
    yt = build("youtube", "v3", credentials=cred)
    y = t["youtube"]
    r = yt.videos().insert(part="snippet,status",
        body={"snippet": {"title": y["title"], "description": y["description"]}, "status": {"privacyStatus": "public"}},
        media_body=MediaFileUpload(str(video), resumable=True)).execute()
    return f"https://youtube.com/shorts/{r['id']}"

def post_zenn(t, video, e, d):
    repo = pathlib.Path(e["ZENN_REPO"]).expanduser()
    slug = f"hundred-day-{int(d.split('_')[0]):02d}-challenge"
    z = t["zenn"]
    (repo / "articles" / f"{slug}.md").write_text(
        f'---\ntitle: "{z["title"]}"\nemoji: "🛠"\ntype: "idea"\ntopics: ["100日チャレンジ"]\npublished: true\n---\n\n{z["body"]}\n')
    for c in (["add", f"articles/{slug}.md"], ["commit", "-m", f"day{d}"], ["push"]):
        subprocess.run(["git", "-C", str(repo), *c], check=True)
    return f"zenn:{slug}"

def cmd_post(d, dry):
    p = load(d); e = env(); v = DR / d / "demo.mp4"; v = v if v.exists() else None
    for tg in p["approved"]:
        if tg in p["posted"]: continue
        if dry: print(tg, json.dumps(p["texts"].get(tg), ensure_ascii=False)); continue
        f = {"x": post_x, "bluesky": post_bsky, "youtube": post_youtube}.get(tg)
        try:
            p["posted"][tg] = f(p["texts"], v, e) if f else post_zenn(p["texts"], v, e, d)
        except Exception as ex:
            print(f"{tg} 失敗: {ex}", file=sys.stderr)
        save(d, p)

a = sys.argv[1:]
if not a: sys.exit(__doc__)
c = a[0]
if c == "draft": cmd_draft(a[1])
elif c == "shoot": cmd_shoot(a[1])
elif c == "list": cmd_list()
elif c == "approve": cmd_approve(a[1], a[2:])
elif c == "post": cmd_post(a[1], "--dry" in a)
else: sys.exit(__doc__)

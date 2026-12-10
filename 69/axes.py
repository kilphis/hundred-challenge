# 縦の2つの軸(天気 → 楽団、作業 → 船員の歌)と拍の判定を、時間の帯に並べて見せる
from html import escape

_作業の色 = {"綱": "hsl(32 90% 58%)", "甲板": "hsl(190 80% 55%)"}


def 三つの軸(log, 記録, t, 天気名, 天気の楽器, 音色):
    end = log[-1]["終"] or 1.0
    x = lambda s: f"{100 * s / end:.3f}%"  # 秒 → 帯の横位置

    def seg(e, body, color, title):
        return (f'<div title="{escape(title)}" style="position:absolute;left:{x(e["始"])};width:calc({x(e["終"] - e["始"])} - 1px);'
                f'top:2px;bottom:2px;background:{color};border-radius:3px;font-size:10px;color:#fff;overflow:hidden;'
                f'text-align:center;line-height:20px">{body}</div>')

    rows = {"天気(楽団)": [], "作業": [], "歌っている声": []}
    for e in log:
        w = e["天気"]
        rows["天気(楽団)"].append(seg(e, 天気名[w], f"hsl(215 45% {62 - 12 * w}%)", f"{天気名[w]}: 楽器 {天気の楽器[w]} 段"))
        if e["作業"]:
            rows["作業"].append(seg(e, e["作業"], _作業の色.get(e["作業"], "#888"), f"作業 {e['作業']}"))
        tune_応え = e["状態"] in ("2", "3")  # hub とサビが応えの行
        歌う = e["作業"] and 音色 != "歌声" and (tune_応え or 音色 == "全部")
        if 音色 == "歌声":
            rows["歌っている声"].append(seg(e, "●" * e["歌い手"], "hsl(280 30% 45%)", "歌声だけ(前の形)"))
        elif 歌う:
            rows["歌っている声"].append(seg(e, "●" * e["歌い手"], "hsl(350 60% 52%)" if tune_応え else "hsl(350 35% 42%)",
                                       f"{'応え(大勢)' if tune_応え else '呼びかけ(音頭取り)'} 声 {e['歌い手']}"))
    引く = "".join(
        f'<div title="{escape(r["結果"])}" style="position:absolute;left:{x(r["命令"])};top:0;bottom:0;width:2px;'
        f'background:{"#6f6" if "揃った" in r["結果"] else "#f66" if "外れた" in r["結果"] else "#999"}"></div>'
        for r in 記録 if r["名前"] == "引く")
    now = f'<div style="position:absolute;left:{x(min(t, end))};top:0;bottom:0;width:2px;background:#ffd36b;box-shadow:0 0 6px #ffd36b"></div>'

    html = ['<div style="font:12px sans-serif;color:#cfd8e3;background:#101826;padding:8px 10px;border-radius:8px">']
    for name, cells in rows.items():
        extra = 引く if name == "歌っている声" else ""
        html.append(f'<div style="display:flex;align-items:center;margin:3px 0"><div style="width:7em">{name}</div>'
                    f'<div style="position:relative;flex:1;height:24px;background:#1b2536;border-radius:4px">{"".join(cells)}{extra}{now}</div></div>')
    当たり = sum("揃った" in r["結果"] for r in 記録 if r["名前"] == "引く")
    外れ = sum("外れた" in r["結果"] for r in 記録 if r["名前"] == "引く")
    html.append(f'<div style="margin-top:4px;opacity:.8">縦の軸は待たずに効く。天気 = 楽団の楽器の数、作業中だけ船員が歌う'
                f'(濃い赤 = 応え、薄い赤 = 呼びかけ)。「引く」: 緑 = 揃った {当たり} 回、赤 = 外れた {外れ} 回、灰 = 綱を引いていない</div></div>')
    return "".join(html)

require_relative "model"

def check(name, got, want)
  ok = got == want
  puts "#{ok ? 'ok  ' : 'FAIL'} #{name}#{ok ? '' : " got=#{got.inspect} want=#{want.inspect}"}"
  $fail = true unless ok
end

# example.png の歌詞。本人が付けた連結は was|a, put|to, name|of, of|the, was|the, that|put
t1 = "There once was a ship that put to sea"
t2 = "The name of the ship was the Billy O' Tea"
check "was|a と put|to は候補に出る", Model.link_candidates(t1), [0, 2, 6] # there|once, was|a, put|to
check "name|of は候補に出る", Model.link_candidates(t2).include?(1), true
check "the|ship は出ない(the は母音で終わる)", Model.link_candidates(t2).include?(3), false
check "句読点では切れる", Model.link_candidates("stop, and go"), []

check "toggle 付ける", Model.toggle_mark(l = Model.new_line("a b"), "link", 0), true
check "toggle 消す", Model.toggle_mark(l, "link", 0), false
check "marks 空", l["marks"], []

lines = Model.build_lines("a\nb\n\nc")
lines[1]["start"] = 5.0
lines[0]["start"] = 1.0
check "build_lines の行数", lines.size, 3
check "引き継ぎ", Model.build_lines("a\nb\nc", lines)[1]["start"], 5.0
check "文字が変わると捨てる", Model.build_lines("a\nX\nc", lines)[1]["start"], nil
lines[2]["start"] = 9.0
check "current_index", [0.5, 1.0, 6.0, 20.0].map { |t| Model.current_index(lines, t) }, [nil, 0, 1, 2]
check "vid URL", Model.parse_vid("https://www.youtube.com/watch?v=qP-7GNoDJ5c&t=3"), "qP-7GNoDJ5c"
check "vid 短縮", Model.parse_vid("https://youtu.be/ErHFQ3r9K2Y"), "ErHFQ3r9K2Y"
check "fmt_time", Model.fmt_time(75.34), "1:15.3"

# ---- 同期歌詞
check "題名の飾りを落とす", Model.clean_title("Nathan Evans - Wellerman (Official Video) | VEVO"), "Nathan Evans - Wellerman"
check "題名の (Sea Shanty) は残す", Model.clean_title("Wellerman (Sea Shanty)"), "Wellerman (Sea Shanty)"
lrc = "[00:02.58] There once was a ship\n[00:05.25] The name of the ship\n[01:10.00]\n[01:12.5] Soon may the Wellerman come"
sy = Model.parse_lrc(lrc)
check "lrc 3行(空は捨てる)", sy, [[2.58, "There once was a ship"], [5.25, "The name of the ship"], [72.5, "Soon may the Wellerman come"]]
mine = Model.build_lines("there once was a ship,\nSoon may the wellerman come\nsomething else")
check "align 件数", Model.align(mine, sy), 2
check "align 時刻", mine.map { |l| l["start"] }, [2.58, 72.5, nil]
check "shift", Model.shift(mine, -3).map { |l| l["start"] }, [0, 69.5, nil]
cs = [{ "duration" => 107, "syncedLyrics" => "x" }, { "duration" => 156, "syncedLyrics" => "x" }, { "duration" => 156 }]
check "rank 長さが近い順", Model.rank(cs, 155).map { |c| c["duration"] }, [156, 107]
check "rank 長さ不明は検索の順", Model.rank(cs, 0).map { |c| c["duration"] }, [107, 156]

check "rank 題名が同じものを先に", Model.rank([{ "artistName" => "A", "trackName" => "x (remix)", "syncedLyrics" => "x" }, { "artistName" => "A", "trackName" => "x", "syncedLyrics" => "x" }], 0, "A - x").map { |c| c["trackName"] }, ["x", "x (remix)"]
# ---- v2: YouTube の字幕
require_relative "timing_captions"
vtt = "WEBVTT\nKind: captions\nLanguage: en\n\n00:00:00.875 --> 00:00:02.791\n♪♪♪\n\n" \
      "00:00:02.875 --> 00:00:05.291\n♪ THERE ONCE WAS A SHIP THAT PUT\nTO SEA ♪\n\n" \
      "00:00:05.375 --> 00:00:05.385\n♪ THERE ONCE WAS A SHIP THAT PUT\n\n" \
      "00:00:10.333 --> 00:00:12.833 align:start\n♪ BLOW, ME BULLY BOYS,\nBLOW (HUH) ♪\n\n" \
      "00:01:02.5 --> 00:01:04.0\n[Music]\n"
cv = TimingCaptions.parse_vtt(vtt)
check "vtt 飾りと空を落とす", cv, [[2.88, "There once was a ship that put to sea"], [10.33, "Blow, me bully boys, blow"]]
check "vtt 時刻は1時間まで", TimingCaptions.secs("01:02:03.5"), 3723.5
check "vtt 小文字の字幕はそのまま", TimingCaptions.clean("Soon may the Wellerman come"), "Soon may the Wellerman come"
mine2 = Model.build_lines("there once was a ship that put to sea\nblow me bully boys blow\nsomething else")
check "vtt を align に渡す", [Model.align(mine2, cv), mine2.map { |l| l["start"] }], [2, [2.88, 10.33, nil]]

puts($fail ? "FAILED" : "all ok")

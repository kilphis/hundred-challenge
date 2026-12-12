# 状態とイベント。ブラウザの操作はここで受けて、データ(Model)を変え、描画(View)を呼ぶ。
# JS 側に残したのは YouTube の埋め込みだけ(window.yt = load / time / seek / toggle / playing)。
require "js"
require "json"

module App
  module_function

  G = JS.global
  # tool: link(⌒) / stretch(∨) / drop(＊)。armed: 次に時刻を打つ行
  S = { song: nil, mode: "setup", tool: "link", cand: true, armed: 0, now: nil }

  def doc = G[:document]
  def by_id(id) = doc.getElementById(id)
  def yt = G[:yt]
  def store = G[:localStorage]

  # ---- 保存 -------------------------------------------------------
  # 曲の本体は songs/<動画ID>.json(server.py)。localStorage は読み込みを速くする写し
  def save
    s = S[:song] or return
    s["at"] = G[:Date].call(:now).to_f.to_i
    json = JSON.generate(s)
    store.setItem("utafu:#{s['vid']}", json)
    store.setItem("utafu:last", s["vid"])
    G[:lyr].call(:put, s["vid"], json)
  end

  # 起動時: サーバーの曲を写しに入れ、写しにしかない曲(これまで付けた分)はサーバーに送る。新しい方が勝つ
  def sync_songs(&done)
    G[:lyr].call(:songs, proc { |j| guard { merge_songs(JSON.parse(j.to_s)); done.call } })
  end

  def merge_songs(remote)
    saved_vids.each do |vid|
      mine = load_saved(vid) or next
      theirs = remote[vid]
      next unless theirs.nil? || mine["at"].to_i > theirs["at"].to_i

      G[:lyr].call(:put, vid, JSON.generate(mine))
    end
    remote.each do |vid, theirs|
      mine = load_saved(vid)
      store.setItem("utafu:#{vid}", JSON.generate(theirs)) if mine.nil? || theirs["at"].to_i >= mine["at"].to_i
    end
  end

  def load_saved(vid)
    raw = store.getItem("utafu:#{vid}").to_s
    raw.empty? || raw == "null" ? nil : JSON.parse(raw)
  end

  def saved_vids
    n = store[:length].to_i
    (0...n).map { |i| store.key(i).to_s }.select { |k| k.start_with?("utafu:") && k != "utafu:last" }.map { |k| k.sub("utafu:", "") }
  end

  def render_saved
    box = by_id("saved")
    pick = by_id("song-pick")
    box[:innerHTML] = ""
    pick[:innerHTML] = ""
    pick.appendChild(View.make("option", nil, "＋ 新しい曲")).setAttribute("value", "")
    cur = S[:song] && S[:song]["vid"]
    saved_vids.each do |vid|
      s = load_saved(vid) or next
      name = s["title"].to_s.empty? ? vid : s["title"]
      b = View.make("button", "chip", "#{name}(#{s['lines'].size}行)")
      View.attr(b, "data-act", "open")
      View.attr(b, "data-vid", vid)
      box.appendChild(b)
      o = View.make("option", nil, name)
      o.setAttribute("value", vid)
      pick.appendChild(o)
    end
    pick[:value] = cur.to_s
  end

  # 曲を切り替える(ヘッダーの選択欄)。空は「新しい曲」= 入力欄を空にして ① へ
  def pick_song(vid)
    return new_song if vid.empty?

    s = load_saved(vid) or return
    show_song(s)
    store.setItem("utafu:last", vid)
    set_mode(s["lines"].any? { |l| l["start"] } ? "mark" : "time")
  end

  def new_song
    %w[in-title in-url in-lyrics].each { |id| by_id(id)[:value] = "" }
    by_id("cands")[:innerHTML] = ""
    S[:cands] = nil
    set_mode("setup")
  end

  # ---- 画面の切り替え ----------------------------------------------
  def set_mode(mode)
    S[:mode] = mode
    by_id("app").setAttribute("data-mode", mode)
    doc.querySelectorAll("#tabs button")[:length].to_i.times do |i|
      b = doc.querySelectorAll("#tabs button").item(i)
      b[:classList].call(:toggle, "on", b.getAttribute("data-mode").to_s == mode)
    end
    redraw if S[:song] && mode != "setup"
    View.set_armed(S[:armed]) if mode == "time"
  end

  def set_tool(tool)
    S[:tool] = tool
    by_id("app").setAttribute("data-tool", tool)
    doc.querySelectorAll("#marktools [data-tool]")[:length].to_i.times do |i|
      b = doc.querySelectorAll("#marktools [data-tool]").item(i)
      b[:classList].call(:toggle, "on", b.getAttribute("data-tool").to_s == tool)
    end
  end

  def redraw = View.draw_all(S[:song], S[:mode] == "mark" && S[:cand])

  def redraw_line(i)
    line = S[:song]["lines"][i]
    View.draw(i, line, S[:mode] == "mark" && S[:cand] ? Model.link_candidates(line["text"]) : nil)
  end

  def show_song(song)
    S[:song] = song
    S[:armed] = song["lines"].index { |l| l["start"].nil? } || song["lines"].size
    S[:now] = nil
    by_id("in-title")[:value] = song["title"].to_s
    by_id("in-url")[:value] = "https://youtu.be/#{song['vid']}"
    by_id("in-lyrics")[:value] = song["lines"].map { |l| l["text"] }.join("\n")
    View.build(song)
    yt.call(:load, song["vid"])
    render_saved
    show_timing_note
  end

  # YouTube の窓の下に、歌い出しをどの版で取ったかと、その版の特徴を出す
  def show_timing_note
    note = Model.timing_note(S[:song])
    box = by_id("timing-note")
    box[:innerHTML] = ""
    return box[:classList].remove("on") unless note

    name = doc.createElement("b")
    name[:textContent] = note[0]
    box.appendChild(name)
    box.appendChild(doc.createTextNode(" " + note[1]))
    box[:classList].add("on")
  end

  # ---- 歌詞入力 → 反映 ---------------------------------------------
  def apply_setup
    lyrics = by_id("in-lyrics")[:value].to_s
    vid = Model.parse_vid(by_id("in-url")[:value].to_s)
    return flash("YouTube の URL(または11文字のID)を入れてください") unless vid
    return flash("歌詞を入れてください") if lyrics.strip.empty?

    old = S[:song] && S[:song]["vid"] == vid ? S[:song] : (load_saved(vid) || {})
    song = { "vid" => vid, "title" => by_id("in-title")[:value].to_s, "lines" => Model.build_lines(lyrics, old["lines"] || []), "timing" => old["timing"] }
    show_song(song)
    save
    render_saved
    set_mode(song["lines"].any? { |l| l["start"] } ? "mark" : "time")
  end

  def flash(msg)
    el = by_id("flash")
    el[:textContent] = msg
    el[:classList].add("show")
    G.call(:setTimeout, proc { el[:classList].remove("show") }, 2600)
  end

  # ---- URL から歌詞と時刻を自動で取る(LRCLIB)-------------------------------
  def auto_find
    vid = Model.parse_vid(by_id("in-url")[:value].to_s) or return flash("先に YouTube の URL を入れてください")
    flash("探しています…")
    yt.call(:load, vid) # 動画の長さを知るために先に読み込む
    typed = by_id("in-title")[:value].to_s.strip
    G[:lyr].call(:title, vid, proc { |t| guard { search_lyrics(vid, typed.empty? ? t.to_s : typed) } })
  end

  def search_lyrics(vid, title)
    by_id("in-title")[:value] = title if by_id("in-title")[:value].to_s.strip.empty?
    G[:lyr].call(:search, Model.clean_title(title), proc { |j| guard { got_candidates(vid, JSON.parse(j.to_s)) } })
  end

  # 時刻の取り方(版)。?timing=v1|v2 でどれか1つだけに強制。なければ v1(LRCLIB) → v2(字幕) の順に試して、取れた段で止める
  def forced_timing = G[:location][:search].to_s[/timing=(v\d)/, 1]

  def got_candidates(vid, list)
    S[:cands] = Model.rank(list, yt.call(:duration).to_f, by_id("in-title")[:value].to_s)
    S[:cand_vid] = vid
    force = forced_timing
    synced = !S[:cands].empty? && !S[:cands].first["syncedLyrics"].to_s.empty?
    server = G[:lyr][:server].to_s == "true"
    # 字幕(v2)は手元の server.py の yt-dlp が要る。公開版(server なし)では試さない
    return find_captions(vid) if server && (force == "v2" || (force.nil? && !synced))
    return flash("同期歌詞が見つかりませんでした。歌詞を貼って ② で手打ちしてください") if !server && !synced && S[:cands].empty?
    return flash("見つかりませんでした。題名を「曲名 アーティスト」に直してもう一度、または ② で手で打ってください") if S[:cands].empty?

    use_candidate(0)
  end

  # v2: YouTube の字幕から時刻を取る(ローカルの yt-dlp 経由。server.py)
  def find_captions(vid)
    flash("字幕を探しています…")
    G[:lyr].call(:captions, vid, proc { |j| guard { got_captions(vid, JSON.parse(j.to_s)) } })
  end

  def got_captions(vid, r)
    synced = TimingCaptions.parse_vtt(r["vtt"])
    if synced.empty?
      return use_candidate(0) unless S[:cands].empty? # 時刻は取れないが、LRCLIB の歌詞だけでも入れる
      return flash("字幕がありませんでした。歌詞を貼るか、② で手で打ってください")
    end
    apply_synced(vid, synced, "", "v2 YouTube の#{r['kind'] == 'auto' ? '自動' : ''}字幕", "v2")
  end

  # 候補 k の歌詞・時刻を反映する(v1)
  def use_candidate(k)
    c = S[:cands][k] or return
    d = yt.call(:duration).to_f
    gap = d > 0 && (c["duration"].to_f - d).abs > 5 ? "。動画と長さが違うので別の候補も試してください" : ""
    apply_synced(S[:cand_vid], Model.parse_lrc(c["syncedLyrics"]), c["plainLyrics"].to_s, "v1 LRCLIB: #{c['artistName']} - #{c['trackName']}#{gap}", "v1")
    render_cands(k)
  end

  # 時刻つきの行 synced([[秒, 文], ...])を反映する。歌詞の欄が空なら歌詞ごと、貼ってあればその行に時刻だけ合わせる
  def apply_synced(vid, synced, plain, label, ver)
    typed = by_id("in-lyrics")[:value].to_s
    old = S[:song] && S[:song]["vid"] == vid ? S[:song] : (load_saved(vid) || {})
    text = typed.strip.empty? ? (synced.empty? ? plain : synced.map { |_, l| l }.join("\n")) : typed
    lines = Model.build_lines(text, old["lines"] || [])
    if typed.strip.empty?
      lines.each_with_index { |l, i| l["start"] = synced[i] && synced[i][0].round(2) } unless synced.empty?
      n = synced.empty? ? 0 : lines.size
    else
      n = Model.align(lines, synced)
    end
    show_song({ "vid" => vid, "title" => by_id("in-title")[:value].to_s, "lines" => lines, "timing" => n.positive? ? ver : old["timing"] })
    save
    render_saved
    flash(n.zero? ? "同期歌詞がなかったので、時刻は ② で打ってください" : "#{n}/#{lines.size}行に時刻を入れました(#{label})")
    set_mode("time") if n.positive?
  end

  def render_cands(cur)
    box = by_id("cands")
    box[:innerHTML] = ""
    return if S[:cands].size < 2

    S[:cands].each_with_index do |c, k|
      b = View.make("button", k == cur ? "chip on" : "chip", "#{c['artistName']} - #{c['trackName']} #{Model.fmt_time(c['duration'].to_f)}")
      View.attr(b, "data-act", "cand")
      View.attr(b, "data-k", k.to_s)
      box.appendChild(b)
    end
  end

  def shift_all(d)
    return unless S[:song]

    Model.shift(S[:song]["lines"], d)
    S[:song]["lines"].each_with_index { |l, i| View.set_time_label(i, l["start"]) }
    View.refresh_hints(S[:song]["lines"])
    save
  end

  # ---- 時刻を打つ ----------------------------------------------------
  def stamp
    lines = S[:song]["lines"]
    i = S[:armed]
    return flash("最後の行まで打ちました。「記号」へ進めます") if i >= lines.size

    lines[i]["start"] = yt.call(:time).to_f.round(2)
    unless S[:song]["timing"]
      S[:song]["timing"] = "v4"
      show_timing_note
    end
    View.set_time_label(i, lines[i]["start"])
    View.refresh_hints(lines)
    S[:armed] = i + 1
    View.set_armed(S[:armed])
    save
  end

  def unstamp
    return if S[:armed] <= 0

    S[:armed] -= 1
    line = S[:song]["lines"][S[:armed]]
    line["start"] = nil
    View.set_time_label(S[:armed], nil)
    View.refresh_hints(S[:song]["lines"])
    View.set_armed(S[:armed])
    save
  end

  # ---- クリック・キー -------------------------------------------------
  def up(node, sel)
    r = node.closest(sel)
    r == JS::Null ? nil : r
  end

  def num(node, name) = node.getAttribute(name).to_s.to_i

  def on_click(e)
    t = e[:target]
    if (b = up(t, "[data-act]"))
      return act(b.getAttribute("data-act").to_s, b)
    end
    if (b = up(t, "#tabs button"))
      return set_mode(b.getAttribute("data-mode").to_s)
    end
    if (b = up(t, "#marktools [data-tool]"))
      return set_tool(b.getAttribute("data-tool").to_s)
    end
    if e[:metaKey].to_s == "true" && S[:song] && (row = up(t, ".line"))
      return seek_line(num(row, "data-i")) # cmd+クリック: どのモードでも、その行の歌い始めへ飛ぶ
    end
    mark_click(t) if S[:mode] == "mark" && S[:song]
    seek_click(t) if S[:mode] == "time" && S[:song]
  end

  def act(name, btn)
    case name
    when "apply" then apply_setup
    when "open" then pick_song(btn.getAttribute("data-vid").to_s)
    when "play" then yt.call(:toggle)
    when "back" then yt.call(:seek, [yt.call(:time).to_f - 3, 0].max)
    when "stamp" then stamp
    when "unstamp" then unstamp
    when "auto" then auto_find
    when "cand" then use_candidate(num(btn, "data-k"))
    when "shift" then shift_all(btn.getAttribute("data-d").to_s.to_f)
    when "seek" then seek_line(num(up(btn, ".line"), "data-i"))
    end
  end

  def seek_line(i)
    line = S[:song]["lines"][i]
    S[:armed] = i if S[:mode] == "time"
    View.set_armed(i) if S[:mode] == "time"
    yt.call(:seek, [line["start"] - 0.3, 0].max) if line["start"]
  end

  def seek_click(t)
    row = up(t, ".line") or return
    seek_line(num(row, "data-i")) if up(t, ".words")
  end

  def mark_click(t)
    song = S[:song]
    if S[:tool] == "link" && (g = up(t, ".gap"))
      i = num(up(g, ".line"), "data-i")
      Model.toggle_mark(song["lines"][i], "link", num(g, "data-w"))
    elsif S[:tool] != "link" && (c = up(t, ".c"))
      i = num(up(c, ".line"), "data-i")
      Model.toggle_mark(song["lines"][i], S[:tool], num(up(c, ".w"), "data-w"), num(c, "data-c"))
    else
      return
    end
    redraw_line(i)
    save
  end

  def on_key(e)
    tag = e[:target][:tagName].to_s
    return if %w[INPUT TEXTAREA].include?(tag) || !S[:song] || S[:mode] == "setup"

    key = e[:key].to_s
    if S[:mode] == "time" && key == " "
      e.preventDefault
      stamp
    elsif S[:mode] == "time" && key == "Backspace"
      e.preventDefault
      unstamp
    elsif key == "k"
      yt.call(:toggle)
    elsif S[:mode] == "mark" && %w[1 2 3].include?(key)
      set_tool(%w[link stretch drop][key.to_i - 1])
    end
  end

  # ---- いま歌っている行を光らせる ---------------------------------------
  def tick
    song = S[:song]
    return unless song && S[:mode] != "setup"

    i = Model.current_index(song["lines"], yt.call(:time).to_f)
    return if i == S[:now]

    S[:now] = i
    View.set_now(i)
  end

  def boot
    doc.addEventListener("click") { |e| guard { on_click(e) } }
    doc.addEventListener("keydown") { |e| guard { on_key(e) } }
    by_id("cand-toggle").addEventListener("change") do |e|
      guard do
        S[:cand] = e[:target][:checked].to_s == "true"
        redraw
      end
    end
    G.addEventListener("resize") { |_| guard { redraw if S[:song] && S[:mode] != "setup" } }
    G.call(:setInterval, proc { guard { tick } }, 120)
    by_id("song-pick").addEventListener("change") { |e| guard { pick_song(e[:target][:value].to_s) } }
    set_tool("link")
    set_mode("setup")
    sync_songs { open_last }
  end

  # 最後に開いていた曲(なければいちばん新しく保存した曲)を開く
  def open_last
    render_saved
    last = store.getItem("utafu:last").to_s
    s = last.empty? || last == "null" ? nil : load_saved(last)
    s ||= saved_vids.filter_map { |v| load_saved(v) }.max_by { |x| x["at"].to_i }
    return unless s

    show_song(s)
    set_mode(s["lines"].any? { |l| l["start"] } ? "mark" : "time")
  end

  def guard
    yield
  rescue StandardError, ScriptError => e
    G[:console].error("utafu: #{e.class}: #{e.message}\n#{e.backtrace.first(4).join("\n")}")
    flash("エラー: #{e.message}")
  end
end

App.guard { App.boot }

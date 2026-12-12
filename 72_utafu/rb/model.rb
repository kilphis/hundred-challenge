# 歌詞と記号のデータ。画面のことは何も知らない(描くのは view.rb)。
# ruby 単体でもテストできる: ruby rb/model_test.rb
#
# song  = { "vid" => "動画ID", "title" => "...", "lines" => [line, ...] }
# line  = { "text" => "There once was a ship", "start" => 12.3 または nil, "marks" => [mark, ...] }
# mark  = { "t" => "link",    "w" => 語の番号, "c" => nil }   … w 番目の語と次の語をつなぐ(⌒)
#         { "t" => "stretch", "w" => 語の番号, "c" => 文字の番号 } … その文字を伸ばす(∨)
#         { "t" => "drop",    "w" => 語の番号, "c" => 文字の番号 } … その文字は落ちる/弱い(＊)
require "json"

module Model
  module_function

  # 歌い出しの取り方(版)ごとの説明。song["timing"] に版の名前が入る。YouTube の窓の下に出す
  TIMING_INFO = {
    "v1" => ["v1 LRCLIB", "公開の同期歌詞DBから、歌詞と行ごとの歌い出しを取った。公式の歌詞に近く、時刻は細かい。DBに無い曲や、動画と長さが違う版では外れる。"],
    "v2" => ["v2 YouTube字幕", "動画の英語字幕から行の時刻を借りた。字幕のある動画なら取れる。字幕は聞こえた通りの文なので歌詞と少し違い、行の区切りも字幕の都合。自動字幕だと時刻が遅れがち。"],
    "v3" => ["v3 強制アラインメント", "歌詞を音声に合わせて、単語ごとの時刻を出した。いちばん正確で、語の長さも分かる。"],
    "v4" => ["v4 手打ち", "自分で聞いて、歌い出しで Space を押した時刻。いちばん確かだが、手間がかかる。"],
  }.freeze

  # 窓の下に出す1行。時刻がまだ1つも無ければ nil
  def timing_note(song)
    return TIMING_INFO[song["timing"]] if song["timing"]

    song["lines"].any? { |l| l["start"] } ? ["取り方の記録なし", "この表示を付ける前に保存した曲。時刻をどの版で取ったかは分からない。「① 歌詞」から自動で探し直すと、版が記録される。"] : nil
  end

  # 母音で終わる音になる語(つづりは子音+e に見えるもの)
  VOWEL_ENDING = %w[the he she me we be].freeze

  def split_words(text) = text.split(/\s+/).reject(&:empty?)

  def letters(word) = word.downcase.gsub(/[^a-z]/, "")

  # 語の最後の「音」が子音か。つづりだけの近似(辞書は使わない)
  def ends_consonant?(word)
    w = letters(word)
    return false if w.empty? || VOWEL_ENDING.include?(w)

    w = w.chomp("e") if w.size > 2 && w.end_with?("e") && !"aeiou".include?(w[-2]) # name → nam
    !"aeiouyw".include?(w[-1])
  end

  def starts_vowel?(word)
    l = letters(word)
    !l.empty? && "aeiou".include?(l[0])
  end

  # 連結しそうな語の境目(= 左の語の番号)。薄い候補として出すだけで、付けるのは本人
  def link_candidates(text)
    ws = split_words(text)
    (0...ws.size - 1).select do |i|
      next false if ws[i].match?(/[,.;:!?]\z/) # 区切りでは切れる
      next false unless ends_consonant?(ws[i])

      a, b = letters(ws[i]), letters(ws[i + 1])
      next false if a.empty? || b.empty?

      starts_vowel?(ws[i + 1]) || (a[-1] == b[0] && !b.start_with?("th", "sh", "ch")) # put|to のような重なり
    end
  end

  def new_line(text) = { "text" => text, "start" => nil, "marks" => [] }

  # 入力欄の文字から行を作る。同じ番号で文字が変わっていない行は、記号と時刻を引き継ぐ
  def build_lines(text, old = [])
    text.lines.map(&:strip).reject(&:empty?).each_with_index.map do |t, i|
      old[i] && old[i]["text"] == t ? old[i] : new_line(t)
    end
  end

  def find_mark(line, t, w, c = nil)
    line["marks"].index { |m| m["t"] == t && m["w"] == w && m["c"] == c }
  end

  # あれば消す、なければ付ける。付けたら true
  def toggle_mark(line, t, w, c = nil)
    i = find_mark(line, t, w, c)
    return line["marks"].delete_at(i) && false if i

    line["marks"] << { "t" => t, "w" => w, "c" => c }
    true
  end

  # 時刻 t に歌っている行(開始時刻が t 以前でいちばん遅いもの)。まだなら nil
  def current_index(lines, t)
    best = nil
    lines.each_with_index do |l, i|
      s = l["start"]
      best = i if s && s <= t && (best.nil? || s >= lines[best]["start"])
    end
    best
  end

  # ---- 同期歌詞(LRCLIB)から歌詞と時刻を取る ----------------------------------
  # YouTube の題名を検索語にする。(Official Video) などの飾りと「| チャンネル名」を落とす
  def clean_title(t)
    t.to_s.split("|").first.to_s
      .gsub(/[(\[][^)\]]*(official|video|lyric|audio|mv|hd|4k|visuali[sz]er)[^)\]]*[)\]]/i, "")
      .gsub(/\s+/, " ").strip
  end

  # "[00:02.58] There once..." → [[2.58, "There once..."], ...]。空の行(間奏)は捨てる
  def parse_lrc(lrc)
    lrc.to_s.lines.filter_map do |ln|
      m = ln.match(/\A\s*\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*?)\s*\z/) or next
      m[3].empty? ? nil : [m[1].to_i * 60 + m[2].to_f, m[3]]
    end
  end

  # 候補を並べ直す。同期歌詞があるものだけ(なければ先頭1つ)。動画の長さが±5秒以内のものを先に、そのなかは検索の順
  # 題名が「アーティスト - 曲名」と同じものはさらに先に
  def rank(list, vdur = 0, title = "")
    synced = list.select { |c| !c["syncedLyrics"].to_s.empty? }
    return list.first(1) if synced.empty?

    want = norm_words(title)
    keys = lambda do |c, i|
      far = vdur > 0 && (c["duration"].to_f - vdur).abs > 5 ? 1 : 0
      [far, norm_words("#{c['artistName']} #{c['trackName']}") == want ? 0 : 1, i]
    end
    synced.each_with_index.sort_by { |c, i| keys.call(c, i) }.map(&:first).first(5)
  end

  def norm_words(s) = s.downcase.gsub(/[^a-z0-9' ]/, " ").split

  # 自分で貼った歌詞の各行に、同期歌詞のいちばん似た行(前の行より後ろ)の時刻を入れる。見つからない行は nil のまま
  def align(lines, synced)
    p = 0
    lines.each do |l|
      a = norm_words(l["text"]).uniq
      best, bs = nil, 0.5
      (p...[p + 8, synced.size].min).each do |j|
        b = norm_words(synced[j][1]).uniq
        u = (a | b).size
        sc = u.zero? ? 0 : (a & b).size.to_f / u
        best, bs = j, sc if sc >= bs
      end
      l["start"] = best ? synced[best][0].round(2) : nil
      p = best + 1 if best
    end
    lines.count { |l| l["start"] }
  end

  # 全部の時刻を d 秒ずらす(0 未満にはしない)
  def shift(lines, d)
    lines.each { |l| l["start"] = [(l["start"] + d).round(2), 0].max if l["start"] }
  end

  def parse_vid(url)
    s = url.to_s.strip
    return s if s.match?(/\A[\w-]{11}\z/)

    s[%r{(?:v=|youtu\.be/|embed/|shorts/)([\w-]{11})}, 1]
  end

  # 歌い出しから次の歌い出しまでがこの秒数より短い行だけ、次の語のヒントを出す
  SHORT_GAP = 3.0

  def short_gap?(line, nxt)
    a = line["start"]
    b = nxt && nxt["start"]
    !a.nil? && !b.nil? && b - a < SHORT_GAP
  end

  def fmt_time(sec)
    return "--:--" unless sec

    format("%d:%04.1f", (sec / 60).floor, sec % 60)
  end
end

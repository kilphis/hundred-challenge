# v2: YouTube の字幕(VTT)から [[秒, 文], ...] を取る。parse_lrc と同じ形なので Model.align にそのまま渡せる。
# DOM も require "js" も持たない(ローカルの ruby でテストできる)。

module TimingCaptions
  module_function

  # "00:02.875" / "01:02:03.5" → 秒
  def secs(s)
    s.split(":").map(&:to_f).inject(0) { |a, x| a * 60 + x }
  end

  # 飾りを落とす: <00:01.2><c>タグ</c>、♪、[Music]、(HUH)。大文字だけの字幕は文頭だけ大文字に直す
  def clean(text)
    t = text.gsub(/<[^>]*>/, "").gsub(/[♪♫]/, "").gsub(/\[[^\]]*\]|\([^)]*\)/, "").gsub(/\s+/, " ").strip
    t == t.upcase && t =~ /[A-Z]/ ? t.downcase.sub(/\A./) { |c| c.upcase } : t
  end

  # 返すのは歌い出しの時刻つきの行。空の行・直前と同じ行・10ms 前後の「流れ字幕の重複」は捨てる
  def parse_vtt(vtt)
    out = []
    vtt.to_s.gsub("\r", "").split(/\n{2,}/).each do |blk|
      ls = blk.split("\n")
      i = ls.index { |l| l.include?("-->") } or next
      m = ls[i].match(/\A\s*([\d:.]+)\s*-->\s*([\d:.]+)/) or next
      st, en = secs(m[1]), secs(m[2])
      next if en - st < 0.1

      t = clean(ls[(i + 1)..].join(" "))
      next if t.empty? || (out.last && out.last[1] == t)

      out << [st.round(2), t]
    end
    out
  end
end

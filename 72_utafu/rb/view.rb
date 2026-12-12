# 歌詞の行を DOM に組み、記号を SVG で重ねて描く。状態は持たない(main.rb が持つ)。
#
# 行の DOM:  div.line[data-i] > button.time + div.words > (span.w[data-w] > span.c[data-c]*)  と  span.gap[data-w] を交互に + svg.ov
#   .gap は語と語のあいだ(⌒をつなぐ場所)、.c は1文字(∨ や ＊ を付ける場所)
# 記号の座標は、文字の span の getBoundingClientRect を測って決める(だから表示されているときにしか描けない)
module View
  module_function

  NS = "http://www.w3.org/2000/svg".freeze

  def doc = JS.global[:document]

  def make(tag, cls = nil, text = nil)
    e = doc.createElement(tag)
    e[:className] = cls if cls
    e[:textContent] = text if text
    e
  end

  def svg(tag, attrs)
    e = doc.createElementNS(NS, tag)
    attrs.each { |k, v| e.setAttribute(k.to_s, v.to_s) }
    e
  end

  def attr(node, name, val) = node.setAttribute(name, val.to_s)

  def build(song)
    box = doc.getElementById("lyrics")
    box[:innerHTML] = ""
    lines = song["lines"]
    lines.each_with_index { |line, i| box.appendChild(build_line(i, line, lines[i + 1])) }
    refresh_hints(lines)
  end

  def build_line(i, line, nxt = nil)
    row = make("div", "line")
    attr(row, "data-i", i)
    time = make("button", "time", Model.fmt_time(line["start"]))
    attr(time, "data-act", "seek")
    row.appendChild(time)
    words = make("div", "words")
    ws = Model.split_words(line["text"])
    ws.each_with_index do |w, wi|
      span = make("span", "w")
      attr(span, "data-w", wi)
      w.each_char.with_index do |ch, ci|
        c = make("span", "c", ch)
        attr(c, "data-c", ci)
        span.appendChild(c)
      end
      words.appendChild(span)
      next if wi == ws.size - 1

      gap = make("span", "gap")
      attr(gap, "data-w", wi)
      words.appendChild(gap)
    end
    words.appendChild(svg("svg", class: "ov"))
    row.appendChild(words)
    # 次の行の歌い出しの語を、右に点線でうっすら出す(間が短いので、先に見えるように)
    nw = nxt && Model.split_words(nxt["text"]).first
    row.appendChild(make("span", "next", nw)) if nw
    row
  end

  # 次の歌い出しまでが短い行だけ、右の点線のヒントを出す
  def refresh_hints(lines)
    lines.each_with_index do |line, i|
      hint = row(i).querySelector(".next")
      next if hint == JS::Null

      hint[:classList].call(:toggle, "show", Model.short_gap?(line, lines[i + 1]))
    end
  end

  def row(i) = doc.querySelector(".line[data-i=\"#{i}\"]")

  def set_time_label(i, sec)
    row(i).querySelector(".time")[:textContent] = Model.fmt_time(sec)
  end

  # 行 i の記号を描き直す。cands が nil でなければ、連結の候補を薄く出す
  def draw(i, line, cands)
    words = row(i).querySelector(".words")
    ov = words.querySelector("svg.ov")
    ov[:innerHTML] = ""
    base = words.getBoundingClientRect
    ox = base[:left].to_f
    oy = base[:top].to_f
    wl = words.querySelectorAll(".w")
    box = lambda do |node|
      r = node.getBoundingClientRect
      [r[:left].to_f - ox, r[:top].to_f - oy, r[:right].to_f - ox, r[:bottom].to_f - oy]
    end
    chars = ->(wi) { wl.item(wi).querySelectorAll(".c") }
    char_box = ->(wi, ci) { box.(chars.(wi).item(ci)) }
    last_box = ->(wi) { cs = chars.(wi); box.(cs.item(cs[:length].to_i - 1)) }

    link = lambda do |wi, cls|
      a = last_box.(wi)
      b = char_box.(wi + 1, 0)
      x1 = (a[0] + a[2]) / 2
      x2 = (b[0] + b[2]) / 2
      next if x2 <= x1 + 4 # 行が折り返しているときは描かない

      y = [a[1], b[1]].min + 3
      h = 17
      ov.appendChild(svg("path", class: cls, d: "M#{x1} #{y} C#{x1} #{y - h} #{x2} #{y - h} #{x2} #{y}"))
    end

    linked = line["marks"].select { |m| m["t"] == "link" }.map { |m| m["w"] }
    (cands || []).each { |wi| link.(wi, "mk cand") unless linked.include?(wi) }
    line["marks"].each do |m|
      case m["t"]
      when "link" then link.(m["w"], "mk")
      when "stretch"
        b = char_box.(m["w"], m["c"])
        x = (b[0] + b[2]) / 2
        y = b[3] - 1
        ov.appendChild(svg("path", class: "mk", d: "M#{x - 9} #{y} L#{x} #{y + 9} L#{x + 9} #{y}"))
      when "drop"
        b = char_box.(m["w"], m["c"])
        t = svg("text", class: "star", x: (b[0] + b[2]) / 2, y: (b[1] + b[3]) / 2 + 9)
        t[:textContent] = "✱"
        ov.appendChild(t)
      end
    end
  end

  def draw_all(song, show_cands)
    song["lines"].each_with_index do |line, i|
      draw(i, line, show_cands ? Model.link_candidates(line["text"]) : nil)
    end
  end

  def set_now(i)
    doc.querySelectorAll(".line.now")[:length].to_i.times { doc.querySelector(".line.now")[:classList].remove("now") }
    return unless i

    r = row(i)
    r[:classList].add("now")
    opts = JS.eval("return {block: 'center', behavior: 'smooth'}")
    r.call(:scrollIntoView, opts)
  end

  def set_armed(i)
    doc.querySelectorAll(".line.armed")[:length].to_i.times { doc.querySelector(".line.armed")[:classList].remove("armed") }
    row(i)[:classList].add("armed") if i && row(i).to_s != "null"
  end
end

#!/bin/bash
# MOC.md を作り直す: okimochi.base の表の埋め込みと、各日の okimochi.md へのリンク一覧。
# 一覧は 30_Areas/homepage/tools/gen_days.mjs も読むので、折りたたみにして残す。
# okimochi.base は titles の行(題名)だけを書き換える。列や並びは Obsidian で変えてよい。
# 内容欄は README の表から取る(表に無い日はディレクトリ名)。/hundred-tidy の改名後に呼ぶ。
cd "$(dirname "$0")"
# 書いたうちに入らない行: 空行と、見出しだけの行(「- 思い:」など)
blank='^[[:space:]]*$|^- *[^ ]*(:|：)[[:space:]]*$'
{
  echo "---"
  echo "tags: [100日チャレンジ]"
  echo "---"
  echo "# 100日チャレンジ MOC"
  echo
  echo "表は [[70_hundred_challenge/okimochi.base|okimochi.base]]。このノートは \`./make_moc.sh\` で作り直す(手で編集しない)。"
  echo
  echo "![[70_hundred_challenge/okimochi.base#すべて]]"
  echo
  echo "> [!note]- 箇条書きの一覧(ホームページの生成が読む)"
  for d in $(ls -d [0-9]* 2>/dev/null | sort -n); do
    [ -d "$d" ] || continue
    n=$((10#${d%%_*}))   # 01 → 1(README の Day 欄に合わせる)
    what=$(awk -F'|' -v n="$n" '$2 ~ "^ *"n" *$" {gsub(/^ +| +$/,"",$3); print $3; exit}' README.md)
    [ -n "$what" ] || what=$d
    if [ -f "$d/okimochi.md" ] && grep -qvE "$blank" "$d/okimochi.md"; then
      box="[x]"
    else
      box="[ ]"
    fi
    echo "> - $box Day $n [[70_hundred_challenge/$d/okimochi|$d]] — $what"
  done
} > MOC.md
echo "MOC.md: $(grep -c '^> - ' MOC.md) 件のリンク"
# 題名を okimochi.base に入れる(|フォルダ名::題名|… の1本の文字列)
[ -f okimochi.base ] && perl -CSD -Mutf8 -i -0777 -pe '
  BEGIN {
    local $/ = "\n"; open my $f, "<:utf8", "MOC.md" or die;
    while (<$f>) { $t .= "|$1::$2" if /Day \d+ \[\[[^|]+\|([^\]]+)\]\] — (.*)$/ }
    $t =~ s/["\\]//g; $t =~ s/\x27/\x27\x27/g;
  }
  s/^  titles:.*(?:\n {3,}.*)*/  titles: \x27"$t|"\x27/m' okimochi.base

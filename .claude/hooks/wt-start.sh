#!/bin/bash
# SessionStart: worktree のセッションなら、
#  - .gitignore 済みで worktree に来ない proposals.md と CLAUDE.md を、main の実物へのリンクにする
#  - どこで作業しているか(worktree・main・日のフォルダ)を Claude に伝える
# main で動くセッションでは何もしない。
in=$(cat)
cwd=$(jq -r '.cwd // empty' <<<"$in")
cd "${cwd:-$PWD}" 2>/dev/null || exit 0
root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
gd=$(git rev-parse --absolute-git-dir)
common=$(cd "$(git rev-parse --git-common-dir)" && pwd)
[ "$gd" = "$common" ] && exit 0
main=$(dirname "$common")
branch=$(git -C "$root" symbolic-ref --short HEAD 2>/dev/null)

for f in proposals.md CLAUDE.md; do
  [ -e "$main/$f" ] && [ ! -e "$root/$f" ] && ln -s "$main/$f" "$root/$f"
done

# 日のフォルダ: 起動したフォルダ(c が HUNDRED_DAY で渡す)→ 無ければ番号が最大の日
day=${HUNDRED_DAY:-$(ls -1 "$root" | grep -E '^[0-9]+(_|$)' | sort -n | tail -1)}
# hnew で作ったばかりの空の日のフォルダは git に載らないので、worktree 側にも作っておく
[ -n "$HUNDRED_DAY" ] && mkdir -p "$root/$HUNDRED_DAY"

msg="このセッションは git worktree で動いています(並列セッションの衝突よけ)。
- 作業フォルダ: $root(ブランチ $branch)。ファイルは必ずこの中のパスで読み書きする。main 側のパス $main/... を直接書き換えない
- 今日の日のフォルダ: $root/$day
- proposals.md と CLAUDE.md は main の実物へのリンク(.gitignore 済み)
- 返事を終えるたびに Stop フックが commit と main への取り込みをする。止められたら指示どおりに commit・衝突解消をする
- ビルド成果物(.venv・target・node_modules)はこの worktree には無いので、要るときは作り直す
- アプリの動作確認をユーザーに頼むときは、取り込み後の main 側のパス($main/$day)で案内する"
# 起動時に作った CLAUDE.md のリンクはそのセッションでは自動で読まれないので、中身をそのまま渡す
[ -f "$main/CLAUDE.md" ] && msg="$msg

--- 百チャレの CLAUDE.md(main の実物。このセッションのルール) ---
$(cat "$main/CLAUDE.md")"
jq -n --arg c "$msg" '{hookSpecificOutput:{hookEventName:"SessionStart", additionalContext:$c}}'

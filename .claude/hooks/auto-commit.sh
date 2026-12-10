#!/bin/bash
# Stop: このセッションの変更を commit し、worktree のセッションなら main に取り込む。
#
#  1. 未 commit の変更があれば、ターンに一度だけ Claude を止め、ファイルを名前で指定して
#     「件名=何を変えたか / 本文=プロンプトの要約」で commit させる(中身は Claude、起きることはフックが保証)
#  2. それでも残っていれば、機械的なメッセージで commit する(取りこぼさない)
#  3. worktree なら: main の上に rebase → main を fast-forward。衝突したらその Claude に直させる
#
#  どの変更が「このセッションのもの」か:
#   - worktree: その worktree の変更は全部(このセッション専用なので。Bash 経由の編集も拾える)
#   - main で動くセッション: track-edit.sh が記録した Write/Edit のファイルだけ(他セッションを巻き込まない)
in=$(cat)
sid=$(jq -r '.session_id // empty' <<<"$in")
active=$(jq -r '.stop_hook_active // false' <<<"$in")
cwd=$(jq -r '.cwd // empty' <<<"$in")
[ -n "$sid" ] || exit 0
cd "${cwd:-${CLAUDE_PROJECT_DIR:-$PWD}}" 2>/dev/null || cd "${CLAUDE_PROJECT_DIR:-$PWD}" || exit 0
root=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
cd "$root" || exit 0
gd=$(git rev-parse --absolute-git-dir)
common=$(cd "$(git rev-parse --git-common-dir)" && pwd)
main=$(dirname "$common")
wt=0; [ "$gd" != "$common" ] && wt=1

state="$HOME/.claude/autocommit"; mkdir -p "$state"
list="$state/$sid.list"; cnt="$state/$sid.blocks"
[ "$active" = true ] || : > "$cnt"          # 新しいターン: 止めた回数を数え直す
blocks=$(wc -l < "$cnt" 2>/dev/null | tr -d ' '); blocks=${blocks:-0}

block() { echo x >> "$cnt"; jq -n --arg r "$1" '{decision:"block", reason:$r}'; exit 0; }
say()   { jq -n --arg m "$1" '{systemMessage:$m}'; exit 0; }
busy()  { local g=$1 m; for m in MERGE_HEAD CHERRY_PICK_HEAD; do [ -e "$g/$m" ] && return 0; done
          [ -d "$g/rebase-merge" ] || [ -d "$g/rebase-apply" ]; }

# --- 取り込みの途中(衝突を直している最中) ---
if busy "$gd"; then
  [ $wt = 1 ] || exit 0
  u=$(git diff --name-only --diff-filter=U)
  [ "$blocks" -lt 3 ] && block "main への取り込み(rebase)が衝突で止まっています。衝突しているファイル:
$u
両方の変更を生かして直し、git add -- <ファイル> → GIT_EDITOR=true git rebase --continue。直せないときは git rebase --abort して、その旨を伝えてください。"
  say "取り込みが衝突で止まったままです($u)。次のターンで直します"
fi

# --- 1・2. commit ---
files=()
if [ $wt = 1 ]; then
  while IFS= read -r f; do files+=("$f"); done < <(git status --porcelain=v1 --untracked-files=all | sed -E 's/^...//; s/.* -> //')
elif [ -s "$list" ]; then
  while IFS= read -r f; do
    case "$f" in "$root"/*) rel="${f#"$root"/}" ;; /*) continue ;; *) rel="$f" ;; esac
    git check-ignore -q -- "$rel" && continue
    [ -n "$(git status --porcelain -- "$rel")" ] && files+=("$rel")
  done < <(sort -u "$list")
fi

if [ ${#files[@]} -gt 0 ]; then
  if [ "$blocks" -lt 1 ]; then
    q=$(printf "'%s' " "${files[@]}")
    block "このターンの変更が commit されていません。次のファイルだけを名前で指定して commit してください(git add -A / . / -a / -f は使わない):
$(printf '  %s\n' "${files[@]}")
件名 = 何を変えたか(日本語で短く)、本文 = このターンのユーザーのプロンプトの要約。
  git add -- $q&& git commit -m '<件名>' -m 'プロンプト: <要約>' -- $q
commit したら、返事は一言で終えてください。"
  fi
  git add -A -- "${files[@]}" >/dev/null 2>&1
  names=$(for f in "${files[@]:0:3}"; do basename "$f"; done | paste -sd, -)
  more=""; [ ${#files[@]} -gt 3 ] && more=" +$(( ${#files[@]} - 3 ))"
  top=$(dirname "${files[0]}" | cut -d/ -f1)
  git commit -q -m "auto($top): $names$more" -m "Co-Authored-By: Claude <noreply@anthropic.com>" \
    -- "${files[@]}" >/dev/null 2>&1
fi
[ $wt = 1 ] || { : > "$list"; exit 0; }

# --- 3. worktree → main に取り込む ---
base=$(git -C "$main" symbolic-ref --short HEAD 2>/dev/null) || say "main が branch 上にないので取り込みを見送りました"
branch=$(git symbolic-ref --short HEAD 2>/dev/null) || exit 0
# 取り込むものがない → worktree を main に追いつかせるだけ(古い中身のまま作業しないように)
[ "$(git rev-list --count "$base..HEAD")" = 0 ] && { git merge -q --ff-only "$base" >/dev/null 2>&1; exit 0; }

lock="$common/hundred-merge.lock"
for i in $(seq 50); do mkdir "$lock" 2>/dev/null && break; sleep 0.2; done
[ -d "$lock" ] || say "ほかのセッションが取り込み中なので、次のターンで取り込みます"
trap 'rmdir "$lock" 2>/dev/null' EXIT

busy "$common" && say "main 側が merge/rebase の途中なので取り込みを見送りました"

# main 側の未 commit(手書き・つぶやき・worktree を使わないセッション)のうち、取り込む変更と重なるものは先に commit
mine=$(git diff --name-only "$base...HEAD")
overlap=()
while IFS= read -r f; do
  [ -n "$f" ] && grep -qxF -- "$f" <<<"$mine" && overlap+=("$f")
done < <(git -C "$main" status --porcelain=v1 --untracked-files=all | sed -E 's/^...//; s/.* -> //')
if [ ${#overlap[@]} -gt 0 ]; then
  git -C "$main" add -A -- "${overlap[@]}" >/dev/null 2>&1
  git -C "$main" commit -q -m "wip: 手元の変更(取り込み前)" -- "${overlap[@]}" >/dev/null 2>&1
fi

if ! git rebase -q "$base" >/dev/null 2>&1; then
  u=$(git diff --name-only --diff-filter=U)
  rmdir "$lock" 2>/dev/null
  if [ "$blocks" -lt 3 ]; then
    block "main への取り込み(rebase)で、ほかのセッションの変更と衝突しました。衝突しているファイル:
$u
両方の変更を生かして直し、git add -- <ファイル> → GIT_EDITOR=true git rebase --continue。直せないときは git rebase --abort して、その旨を伝えてください。"
  fi
  git rebase --abort >/dev/null 2>&1
  say "取り込みで衝突($u)。rebase を取り消しました。次のターンでもう一度試します"
fi

n=$(git rev-list --count "$base..HEAD")
if git -C "$main" merge -q --ff-only "$branch" >/dev/null 2>&1; then
  say "main に取り込みました($n commit)"
else
  say "main に取り込めませんでした(main 側の未 commit と重なっている可能性)。git -C '$main' status を見てください"
fi

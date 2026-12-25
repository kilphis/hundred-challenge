#!/bin/zsh
# day93 の素材ジョブを claude -p で並列に動かす。
#   使い方: jobs/run.sh [--dry] [ジョブ名 ...]   (名前なしなら jobs/*.md のうち _ で始まらないもの全部)
#   環境変数: JOB_MODEL(既定 sonnet) JOB_PAR(既定 3) JOB_SEC(1 ジョブの上限秒、既定 900)
#   各ジョブは `claude -p "/day93-asset <名>"`(スラッシュで始めるので、つぶやきフックが書き写さない)。
#   記録は jobs/runs/<日時>/<ジョブ>.json(.err・.status)。止める: touch jobs/runs/<日時>/STOP(動いているジョブは最後まで)
export PATH="/opt/homebrew/bin:$HOME/.local/bin:$PATH"
HERE="${0:A:h}"; VAULT="$HOME/obVault"
MODEL="${JOB_MODEL:-sonnet}"; PAR="${JOB_PAR:-3}"; SEC="${JOB_SEC:-900}"
dry=0; [[ "$1" == "--dry" ]] && { dry=1; shift; }
jobs=("$@"); (( ${#jobs} )) || jobs=(${$(cd "$HERE" && ls *.md | grep -v '^_')%.md})
if (( dry )); then print -r -- "モデル $MODEL 並列 $PAR 上限 ${SEC}s"; print -rl -- $jobs; exit 0; fi
RUN="$HERE/runs/$(date +%Y-%m-%d_%H%M)"; mkdir -p "$RUN"
run_job() {
  local job="$1" t0=$(date +%s) rc st
  [[ -f "$HERE/$job.md" ]] || { print "skip(定義なし)" > "$RUN/$job.status"; return; }
  [[ -e "$RUN/STOP" ]] && { print "skip(STOP)" > "$RUN/$job.status"; return; }
  cd "$VAULT" || return
  perl -e 'setpgrp(0,0); $SIG{ALRM}=sub{ $SIG{TERM}="IGNORE"; kill "TERM",-$$; sleep 3; kill "KILL",-$$; exit 124 };
           alarm shift; $p=fork; if(!$p){ $SIG{TERM}="DEFAULT"; exec @ARGV or die } waitpid($p,0); exit($?>>8)' \
    "$SEC" claude -p "/day93-asset $job" --model "$MODEL" --output-format json \
    --allowedTools "Bash" "Read" "Write" "Edit" "Glob" "Grep" > "$RUN/$job.json" 2> "$RUN/$job.err"
  rc=$?
  jq -r '.result // empty' "$RUN/$job.json" 2>/dev/null | grep -q "hit your .*limit" && { rc=75; jq -r '.result' "$RUN/$job.json" > "$RUN/LIMIT"; }
  case $rc in 0) st=ok ;; 75) st="利用上限" ;; 124) st="時間切れ" ;; *) st="失敗(rc=$rc)" ;; esac
  print -r -- "$st, $(( $(date +%s) - t0 ))s" > "$RUN/$job.status"
}
for j in $jobs; do
  while (( ${#${(k)jobstates}} >= PAR )); do sleep 5; done
  [[ -e "$RUN/LIMIT" ]] && break
  run_job "$j" &
done
wait
{ print "# 実行記録 $(basename $RUN)"; for f in $RUN/*.status; do print "- ${${f:t}%.status}: $(cat $f)"; done; } > "$RUN/REPORT.md"

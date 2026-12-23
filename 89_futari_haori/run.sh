#!/bin/zsh
# 二人羽織の作文を起動する。使い方: ./run.sh [--check [--quick]] [--replay JSON] [--model NAME] [--web [--port 8089] [--develop] [--open]]
cd "${0:A:h}"

# ローカル LLM(Ollama)に届かなければ、自分で起動する。自分が起動したときだけ、終了時に止める。
if ! curl -s -m 2 localhost:11434/api/tags >/dev/null 2>&1; then
  if [[ " $* " == *" --replay "* ]]; then :; else
    echo "Ollama を起動します..."
    ollama serve >/dev/null 2>&1 &
    OLLAMA_PID=$!
    trap '[[ -n $OLLAMA_PID ]] && kill $OLLAMA_PID 2>/dev/null' EXIT INT TERM
    for _ in {1..20}; do
      curl -s -m 1 localhost:11434/api/tags >/dev/null 2>&1 && break
      sleep 0.5
    done
  fi
fi

if [[ " $* " != *" --replay "* ]]; then
  model=$(uv run --quiet python -c "import defs; print(defs.MODEL)" 2>/dev/null)
  if ! ollama list 2>/dev/null | grep -q "^${model}"; then
    echo "モデル ${model} が未取得です。取り込み: ollama pull ${model}"
    exit 1
  fi
fi

uv run --quiet python app.py "$@"

"""調整で変わるものは全部ここ。数値・文言・プロンプト・方向性。"""
from __future__ import annotations

from pathlib import Path

HERE = Path(__file__).resolve().parent
STORIES_DIR = HERE / "stories"          # 物語の保存先(.gitignore 済み)

# ---- モデル・サーバ ----
OLLAMA_URL = "http://localhost:11434"
MODEL = "gemma4:12b"                    # 遅いときは "qwen3-vl:8b-instruct"
KEEP_ALIVE = "30m"
REQUEST_TIMEOUT = 120.0                 # 秒
SLOW_WARN_SECONDS = 30                  # この秒数を超えたら「遅い」表示
PARALLEL = True                         # False なら3案を逐次に出す(メモリが厳しいとき)

# ---- 遊びの規則(頼りすぎない仕組み) ----
MIN_USER_CHARS = 12                     # 自分の文の最低字数
AI_MAX_CHARS = 80                       # AI 案の上限字数
FORESIGHT_DEFAULT = False               # 先書きモードの既定(OFF。ユーザー決定)
ALLOW_UNDO = True                       # Ctrl+Z で1ターン前まで戻す
NUM_PREDICT = 120
CONTEXT_MAX_CHARS = 3000                # モデルに渡す本文の上限(超えたら古い側を切る)
RETRY_ON_BAD = 1                        # 壊れた案の再要求回数
SIMILAR_THRESHOLD = 0.6                 # 文字バイグラムの重なりがこれ以上なら近い案とみなす
STREAM_FLUSH_SECONDS = 0.05             # 画面更新の間引き

# ---- 3案の方向性: (キー, 表示名, 温度, 指示) ----
DIRECTIONS = [
    ("calm", "静か", 0.5,
     "情景や心の動きを抑えて静かに描く。出来事は小さく、余韻を残す。"),
    ("twist", "意外", 1.0,
     "読者の予想を一つ外す展開を入れる。ただし本文と矛盾しない。"),
    ("vivid", "具体", 0.8,
     "固有の物・数・色・場所を入れて、場面を具体的にする。"),
]

SYSTEM_COMMON = (
    "あなたは日本語の小説の共作者です。"
    "与えられた本文の、次の一文だけを書いてください。"
    "地の文で、前の文に自然につながるように書く。"
    "前置き・説明・括弧・番号・引用符は付けない。"
    "物語を完結させない。登場人物の名前を勝手に増やさない。"
    "一文で、{max_chars}字以内。"
)
USER_TEMPLATE = (
    "本文:\n{story}\n\n"
    "方向: {direction}\n\n"
    "次の一文だけを出力してください。"
)

# 先頭の飾りを剥がす正規表現(上から順に適用)
STRIP_PATTERNS = [
    r"^\s*(はい[、,。]?|承知しました[。、]?|続きです[:：]?|次の一文[:：]?|続き[:：])\s*",
    r"^\s*[\d１-９]+[\.\)）．、]\s*",
    r"^\s*[-*・●■]\s*",
    r"^[「『\"“”]+",
    r"[」』\"“”]+$",
]

# ---- 文言 ----
TITLE = "二人羽織の作文"
LOCK_HINT = "自分の文を書くと案が出ます"
NEED_HINT = "あと {n} 字"
SLOW_HINT = "遅いです。Esc で中止して自分の文を書けます"
GEN_FAIL = "(この案は出ませんでした)"
SERVER_FAIL = "ローカル LLM に届きません(案は出ませんが、自分の文で進められます)"
OWN_LABEL = "自分案"
FORESIGHT_PROMPT = "先書き: 案を見る前に、自分なら次をどう書く?"
HELP_TEXT = (
    "Enter 確定 / 1-3 案を選ぶ / 4 自分案 / e 書き換え\n"
    "Ctrl+P 先書き切替 / Esc 生成中止・書き換えやめ / Ctrl+Z 取り消し\n"
    "Ctrl+D おわり / Ctrl+T テーマ / Ctrl+Q 終了\n\n"
    "規則: 案は3つ。自分の文を挟まないと次の案は出ません。"
)

# 状態ごとの操作ヒント(画面の最下行)
HINTS = {
    "write": "Enter:確定  Ctrl+P:先書き  Ctrl+Z:取り消し  Ctrl+D:おわり  ?:ヘルプ",
    "foresight": "Enter:自分案を確定  Ctrl+P:先書き切替  Ctrl+Z:取り消し  Ctrl+D:おわり",
    "gen": "生成中  Esc:中止して自分の文を書く",
    "pick": "1-3:案を選ぶ  4:自分案  e:書き換えて使う  Ctrl+Z:取り消し  Ctrl+D:おわり",
    "edit": "書き換えて Enter で採用  Esc:やめる",
}

# ---- 色(明るい配色を既定) ----
COLOR_USER = "#1a5fb4"
COLOR_AI = "#8a8a8a"

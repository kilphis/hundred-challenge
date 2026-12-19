-- 書き置き1通 = notes 1行 + versions 複数行(上書きのたびに版が増える。過去の版は消さない)
CREATE TABLE IF NOT EXISTS notes (
  id         TEXT PRIMARY KEY,           -- URL 用の短いランダム文字列
  created_at INTEGER NOT NULL,           -- epoch ms
  updated_at INTEGER NOT NULL,
  pw_hash    TEXT,                       -- PBKDF2(SHA-256) の base64。パスワード無しなら NULL
  pw_salt    TEXT,
  pw_iter    INTEGER,
  is_public  INTEGER NOT NULL DEFAULT 1, -- 1 なら壁・ランダムに出る
  latest_ver INTEGER NOT NULL DEFAULT 1
);
CREATE INDEX IF NOT EXISTS idx_notes_updated ON notes(updated_at DESC);

CREATE TABLE IF NOT EXISTS versions (
  note_id    TEXT NOT NULL REFERENCES notes(id),
  ver        INTEGER NOT NULL,
  body       TEXT NOT NULL,              -- 台紙 JSON(chosenjo.note.v1 と同じ形)
  created_at INTEGER NOT NULL,
  PRIMARY KEY (note_id, ver)
);

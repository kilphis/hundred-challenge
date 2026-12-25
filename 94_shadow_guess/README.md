# 影当てクイズ

3D モデルの影を見て、何かを4択で当てる。`./run.sh`(開発モードは `./run.sh --develop`)。
Streamlit 版は `./run_st.sh`(http://localhost:8594、ルールは `app.py`)。

- モデル: `asset1204/models` から11個を `parts/` にコピーし、`uv run make_models.py` で `models/*.glb` にする(API 不要)
- 任意: `uv run fetch.py` で Sketchfab のモデルに差し替える(`.env` のトークンが要る。`data.js` が上書きされる)
- 公開: `./deploy.sh`(Cloudflare Workers の静的配信。`./deploy.sh --local` で手元確認)

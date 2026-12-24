# 影当てクイズ

3D モデルの影を見て、何かを4択で当てる。`./run.sh`(開発モードは `./run.sh --develop`)。

- モデル: `asset1204/models` から11個を `parts/` にコピーし、`uv run make_models.py` で `models/*.glb` にする(API 不要)
- 任意: `uv run fetch.py` で Sketchfab のモデルに差し替える(`.env` のトークンが要る。`data.js` が上書きされる)

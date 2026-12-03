# day54 バランスシート探偵

架空の会社のBSをクイズで読み解き、最後に「年7%をうたう架空の不動産ファンド」のBSから怪しいところを見抜く(Svelte 5 + Vite)。

- 起動: `cd 54 && npm run dev`(初回は `npm i`)
- 流れ: 段階クイズ5つ(左右の釣り合い → 流動比率 → 自己資本比率 → 資産の中身 → 分配金の出どころ)→ 最終問題で怪しい科目をクリック → 答え合わせ → 仕上げ3問 → ランク
- 中身の定義(数字・文言はここだけ直せばよい)
  - `src/defs/companies.js` 会社ごとのBSと「1年のお金の動き」。左右が釣り合わないとコンソールに警告
  - `src/defs/stages.js` 段階ごとの説明と設問
  - `src/defs/final.js` 最終問題の怪しい科目(flags)・怪しくない科目(neutral)・仕上げの設問・ランク
- 画面: `src/App.svelte`(画面の切り替え)、`src/lib/BalanceSheet.svelte`(金額に比例した箱のBS)、`src/lib/Quiz.svelte`(1問ぶん)
- 撮影: `./shot.sh <名前> "at=stage3"`(at=stage1〜5 / pick / reveal でその画面から)

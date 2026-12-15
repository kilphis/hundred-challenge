---
tags: [100日チャレンジ, kaggle]
---

# Titanic 提出記録

コンペ: <https://www.kaggle.com/competitions/titanic>(指標は accuracy、1日10回まで提出できる)
CV = `common.R` の `cv_score()`(5分割×3回、seed 固定)。LB = 公開スコア(test 418人)。

| # | 日付 | 変えたこと | CV | LB | 気づき |
|---|---|---|---|---|---|
| 0 | 12-15 | (参考)「女なら生存、男なら死亡」の1行ルール(`gender_submission.csv` と同じ) | 0.787(train 全体で数えた) | 提出していない | 基準線。これを超えないと「学習した意味」が無い |
| 1 | 12-15 | ベースライン: ロジスティック回帰、Pclass Sex Age Fare Embarked | 0.788 ± 0.006 | 0.74880 | **CV は1行ルールと同じ(0.788 ≒ 0.787)。5列を足しても Sex 1列に勝てていない**。LB が CV より低いのは、418人では1人 = 0.24 pt、accuracy の標準偏差だけで約 ±2 pt 揺れるせいもある |
| 2 | | | | | |

# ベースライン(Claude 担当)。ロジスティック回帰 + 素直な欠損埋めだけ。
# 実行: Rscript 01_baseline.R
source("common.R")

d <- read_titanic()

rec <- recipe(Survived ~ Pclass + Sex + Age + Fare + Embarked, data = d$train) |>
  step_impute_median(Age, Fare) |>      # 欠損は中央値で埋める
  step_impute_mode(Embarked) |>         # 欠損は最頻値で埋める
  step_dummy(all_nominal_predictors())  # Sex, Embarked を 0/1 の列に

wf <- workflow() |>
  add_recipe(rec) |>
  add_model(logistic_reg())

print(cv_score(wf, d$train))
write_submission(wf, d$train, d$test, "submissions/01_baseline.csv")

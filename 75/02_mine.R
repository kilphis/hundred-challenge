# あなたの番。01_baseline.R のコピーから始める。
# 実行: Rscript 02_mine.R   (CV の数字が出て、submissions/02_mine.csv ができる)
# 数字が良くなったら ./submit.sh submissions/02_mine.csv "何を変えたか" で提出し、log.md に1行足す。
source("common.R")

d <- read_titanic()

# ---- 1. 列を作る / 直す(ここが一番効く) ----------------------------------
# d$train と d$test の両方に同じ変換をかけること(片方だけだと学習と予測で列が食い違う)。
# 例の形:  add_features <- function(df) df |> mutate(新しい列 = ...)
# 手がかり: Name, SibSp, Parch, Ticket, Cabin はまだ1つも使っていない。
add_features <- function(df) {
  df
}
d$train <- add_features(d$train)
d$test  <- add_features(d$test)

# ---- 2. recipe: どの列を使い、どう前処理するか ----------------------------
rec <- recipe(Survived ~ Pclass + Sex + Age + Fare + Embarked, data = d$train) |>
  step_impute_median(Age, Fare) |>
  step_impute_mode(Embarked) |>
  step_dummy(all_nominal_predictors())

# ---- 3. モデル: logistic_reg() のままでも、変えてもよい -------------------
# 候補: rand_forest(trees = 500) |> set_engine("ranger") |> set_mode("classification")
#        (ranger は renv に入れてある)
wf <- workflow() |>
  add_recipe(rec) |>
  add_model(logistic_reg())

print(cv_score(wf, d$train))   # ← 0.788 を超えたか
write_submission(wf, d$train, d$test, "submissions/02_mine.csv")

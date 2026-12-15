# 共通部品(Claude 担当)。01_baseline.R も 02_mine.R もこれを source する。
# 中身を変えたいときは、モデルや前処理ではなく「評価のしかた」を変えるときだけ。

suppressPackageStartupMessages({
  library(tidyverse)
  library(tidymodels)
})
tidymodels_prefer()

# ---- 読み込み -------------------------------------------------------------
# Survived は factor にする。最初の水準(yes)が「当てたい側」として評価される。
read_titanic <- function() {
  train <- read_csv("data/train.csv", show_col_types = FALSE) |>
    mutate(Survived = factor(Survived, levels = c(1, 0), labels = c("yes", "no")))
  test <- read_csv("data/test.csv", show_col_types = FALSE)
  list(train = train, test = test)
}

# ---- 評価(交差検証) --------------------------------------------------------
# 公開スコア(LB)は test の半分弱しか見ていない。CV を主、LB を副として見る。
# 5分割 x 3回 = 15回ぶんの accuracy の平均と標準誤差を返す。seed は固定。
cv_score <- function(wf, train, v = 5, repeats = 3, seed = 42) {
  set.seed(seed)
  folds <- vfold_cv(train, v = v, repeats = repeats, strata = Survived)
  fit_resamples(wf, folds, metrics = metric_set(accuracy)) |>
    collect_metrics() |>
    select(mean, std_err, n)
}

# ---- 提出ファイルを書く -----------------------------------------------------
# train 全体で学習し直して test を予測。PassengerId,Survived(0/1)の CSV を出す。
write_submission <- function(wf, train, test, path) {
  fitted <- fit(wf, train)
  pred <- predict(fitted, test) |> pull(.pred_class)
  dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
  tibble(PassengerId = test$PassengerId,
         Survived = as.integer(pred == "yes")) |>
    write_csv(path)
  message("書いた: ", path, "  (生存と予測 ", sum(pred == "yes"), " / ", length(pred), ")")
  invisible(path)
}

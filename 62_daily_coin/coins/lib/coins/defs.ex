defmodule Coins.Defs do
  @moduledoc """
  調整で変わる数値・文言はここに集める。ここだけ読めば調整できる。
  """

  @doc """
  ガチャの等級。上から順に抽選する。
  - weight: 出やすさ(合計に対する割合。合計が100でなくてもよい)
  - min..max: もらえる枚数(min と max を同じにすると固定)
  - sound: priv/static/sfx/ の効果音(asset1204/sfx からコピー)
  """
  def tiers do
    [
      %{id: "normal", name: "ノーマル", weight: 70, min: 10, max: 10, sound: "get_coin"},
      %{id: "rare", name: "レア", weight: 25, min: 50, max: 50, sound: "get_gem"},
      %{id: "super", name: "スーパーレア", weight: 5, min: 500, max: 500, sound: "game_win"}
    ]
  end

  # ボタンを押してから結果が出るまでに鳴らす音
  def roll_sound, do: "game_drumroll"
  def error_sound, do: "ui_error"

  # 「1日」の区切り: UTC からのずれ(日本時間 = +9)。0時で次の日
  def utc_offset_hours, do: 9

  def ranking_size, do: 20
  def history_size, do: 14

  def username_length, do: 2..20
  def password_min, do: 4
end

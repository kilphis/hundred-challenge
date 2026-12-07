defmodule CoinsWeb.Presence do
  @moduledoc """
  いまホーム画面を開いている人を数える(Phoenix.Presence)。
  開いている LiveView のプロセスが track し、閉じる(プロセスが終わる)と自動で外れる。
  同じ人が複数のタブで開いていても、key がユーザー id なので1人として数える。
  """
  use Phoenix.Presence, otp_app: :coins, pubsub_server: Coins.PubSub

  @topic "online"
  def topic, do: @topic

  def track_user(user) do
    track(self(), @topic, to_string(user.id), %{username: user.username, debug: user.debug})
  end

  @doc "いまいる人の一覧。名前の順"
  def online do
    list(@topic)
    |> Enum.map(fn {id, %{metas: [m | _]}} -> %{id: String.to_integer(id), username: m.username, debug: m.debug} end)
    |> Enum.sort_by(& &1.username)
  end
end

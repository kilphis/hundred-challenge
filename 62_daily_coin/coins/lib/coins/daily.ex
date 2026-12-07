defmodule Coins.Daily do
  @moduledoc "1日1回のコイン受け取り・ガチャの抽選・ランキング。"
  import Ecto.Query
  alias Coins.{Repo, Defs}
  alias Coins.Accounts.User
  alias Coins.Daily.Claim

  @topic "ranking"
  def topic, do: @topic

  @doc "今日の日付(Defs.utc_offset_hours の時差で 0 時区切り)"
  def today, do: now_local() |> DateTime.to_date()

  @doc "次の 0 時までのミリ秒"
  def ms_until_tomorrow do
    now = now_local()
    midnight = DateTime.new!(Date.add(DateTime.to_date(now), 1), ~T[00:00:00], "Etc/UTC")
    DateTime.diff(midnight, now, :millisecond)
  end

  # 時差を足した時刻を、UTC の形のまま持つ(日付と 0 時の計算だけに使う)
  defp now_local, do: DateTime.utc_now() |> DateTime.add(Defs.utc_offset_hours() * 3600, :second)

  def tier(id), do: Enum.find(Defs.tiers(), &(&1.id == id))

  @doc "重みで等級を1つ選ぶ。r は 0 以上 1 未満(テスト用に渡せる)"
  def roll(r \\ :rand.uniform()) do
    tiers = Defs.tiers()
    pick(tiers, r * Enum.sum_by(tiers, & &1.weight))
  end

  defp pick([t], _x), do: t
  defp pick([t | rest], x), do: if(x < t.weight, do: t, else: pick(rest, x - t.weight))

  def today_claim(user_id) do
    Repo.one(from c in Claim, where: c.user_id == ^user_id and c.day == ^today())
  end

  @doc """
  今日のぶんを受け取る。2回目は {:error, :already}。
  デバッグ用ユーザー($$$)だけは tier_id で等級を選べる(ふつうのユーザーは無視して抽選)
  """
  def claim(%User{id: id} = user, tier_id \\ nil) do
    tier = (user.debug && tier(tier_id)) || roll()
    amount = Enum.random(tier.min..tier.max)

    result =
      Repo.transaction(fn ->
        attrs = %{user_id: id, day: today(), tier: tier.id, amount: amount}

        case %Claim{} |> Claim.changeset(attrs) |> Repo.insert() do
          {:ok, _} ->
            from(u in User, where: u.id == ^id) |> Repo.update_all(inc: [coins: amount])
            %{tier: tier, amount: amount}

          {:error, _} ->
            Repo.rollback(:already)
        end
      end)

    with {:ok, %{tier: t, amount: n}} <- result do
      require Logger
      Logger.info("ガチャ #{inspect(user.username)} #{t.name} +#{n}枚")
      Phoenix.PubSub.broadcast(Coins.PubSub, @topic, :ranking_changed)
    end

    result
  end

  def ranking do
    Repo.all(
      from u in User,
        where: not u.debug,
        order_by: [desc: u.coins, asc: u.id],
        limit: ^Defs.ranking_size(),
        select: %{id: u.id, username: u.username, coins: u.coins}
    )
  end

  @doc "自分の順位(同じ枚数は同じ順位)。デバッグ用ユーザーは順位なし(nil)で、数にも入らない"
  def rank_of(%User{debug: true}), do: nil

  def rank_of(%User{coins: coins}) do
    Repo.one(from u in User, where: u.coins > ^coins and not u.debug, select: count()) + 1
  end

  def history(user_id) do
    Repo.all(
      from c in Claim,
        where: c.user_id == ^user_id,
        order_by: [desc: c.day],
        limit: ^Defs.history_size()
    )
  end
end

# SQLite のファイルから、いまの Repo(本番なら Neon の Postgres)へユーザーと受け取り履歴を写す。
#
#   set -a; source .secret; set +a
#   MIX_ENV=prod mix run priv/repo/copy_from_sqlite.exs coins_prod.db            # 何を写すか見るだけ
#   MIX_ENV=prod mix run priv/repo/copy_from_sqlite.exs coins_prod.db --apply    # 本当に写す
#   --with-debug を付けるとデバッグ用ユーザーも写す(ふだんは写さない)
#
# - 同じ名前がもう相手にいるユーザーは飛ばす(上書きしない)。
# - id は相手側で新しく振られる。履歴(claims)の user_id はそれに付け替える。
# - パスワードはハッシュのまま写すので、同じパスワードでログインできる。
# - 全部を1つのトランザクションで入れる。途中で失敗したら何も入らない。

alias Coins.Repo

{opts, [path], _} = OptionParser.parse(System.argv(), strict: [apply: :boolean, with_debug: :boolean])
File.exists?(path) || raise "#{path} がありません"

{:ok, conn} = Exqlite.Basic.open(path)

read = fn sql ->
  {:ok, rows, cols} = conn |> Exqlite.Basic.exec(sql) |> Exqlite.Basic.rows()
  cols = Enum.map(cols, &String.to_atom/1)
  Enum.map(rows, &Map.new(Enum.zip(cols, &1)))
end

ts = fn s -> {:ok, dt, _} = DateTime.from_iso8601(s); DateTime.truncate(dt, :second) end

users =
  read.("select * from users order by id")
  |> Enum.filter(&(opts[:with_debug] || &1.debug in [0, false]))

claims = read.("select * from claims order by id")

taken =
  Repo.query!("select username from users").rows |> List.flatten() |> MapSet.new()

{skip, copy} = Enum.split_with(users, &MapSet.member?(taken, &1.username))

IO.puts("写す: #{length(copy)} 人")
for u <- copy do
  n = Enum.count(claims, &(&1.user_id == u.id))
  IO.puts("  #{u.username}  コイン #{u.coins}  履歴 #{n} 件#{if u.debug in [1, true], do: "  (デバッグ用)", else: ""}")
end
for u <- skip, do: IO.puts("飛ばす(同じ名前がもういる): #{u.username}")

if opts[:apply] do
  {:ok, done} =
    Repo.transaction(fn ->
      for u <- copy do
        {1, [%{id: new_id}]} =
          Repo.insert_all(
            "users",
            [
              %{
                username: u.username,
                hashed_password: u.hashed_password,
                coins: u.coins,
                debug: u.debug in [1, true],
                inserted_at: ts.(u.inserted_at),
                updated_at: ts.(u.updated_at)
              }
            ],
            returning: [:id]
          )

        rows =
          for c <- claims, c.user_id == u.id do
            %{
              user_id: new_id,
              day: Date.from_iso8601!(c.day),
              tier: c.tier,
              amount: c.amount,
              inserted_at: ts.(c.inserted_at)
            }
          end

        {n, _} = Repo.insert_all("claims", rows)
        {u.username, n}
      end
    end)

  IO.puts("写しました: " <> Enum.map_join(done, "、", fn {name, n} -> "#{name}(履歴 #{n} 件)" end))
else
  IO.puts("(見るだけ。写すには --apply を付ける)")
end

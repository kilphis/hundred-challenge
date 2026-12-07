defmodule Coins.Repo do
  use Ecto.Repo,
    otp_app: :coins,
    # 開発・テストは SQLite(ファイル1つ、--fresh で消せる)、本番は Postgres(Neon)。config/prod.exs で切り替え
    adapter: Application.compile_env(:coins, :repo_adapter, Ecto.Adapters.SQLite3)
end

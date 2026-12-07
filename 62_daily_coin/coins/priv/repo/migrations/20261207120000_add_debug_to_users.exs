defmodule Coins.Repo.Migrations.AddDebugToUsers do
  use Ecto.Migration

  # $$$ で作るデバッグ用ユーザーの印。ランキングと順位から外す
  def change do
    alter table(:users) do
      add :debug, :boolean, null: false, default: false
    end
  end
end

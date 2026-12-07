defmodule Coins.Repo.Migrations.CreateUsersAndClaims do
  use Ecto.Migration

  def change do
    create table(:users) do
      add :username, :string, null: false
      add :hashed_password, :string, null: false
      add :coins, :integer, null: false, default: 0
      timestamps(type: :utc_datetime)
    end

    create unique_index(:users, [:username])

    # 1日1回は、この (user_id, day) の一意制約で守る
    create table(:claims) do
      add :user_id, references(:users, on_delete: :delete_all), null: false
      add :day, :date, null: false
      add :tier, :string, null: false
      add :amount, :integer, null: false
      timestamps(type: :utc_datetime, updated_at: false)
    end

    create unique_index(:claims, [:user_id, :day])
  end
end

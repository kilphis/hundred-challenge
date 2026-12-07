defmodule Coins.Daily.Claim do
  use Ecto.Schema
  import Ecto.Changeset

  schema "claims" do
    belongs_to :user, Coins.Accounts.User
    field :day, :date
    field :tier, :string
    field :amount, :integer
    timestamps(type: :utc_datetime, updated_at: false)
  end

  def changeset(claim, attrs) do
    claim
    |> cast(attrs, [:user_id, :day, :tier, :amount])
    |> validate_required([:user_id, :day, :tier, :amount])
    |> unique_constraint([:user_id, :day], name: :claims_user_id_day_index)
  end
end

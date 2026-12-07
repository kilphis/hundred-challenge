defmodule Coins.Accounts.User do
  use Ecto.Schema
  import Ecto.Changeset
  alias Coins.Defs

  schema "users" do
    field :username, :string
    field :password, :string, virtual: true, redact: true
    field :hashed_password, :string, redact: true
    field :coins, :integer, default: 0
    # $$$ で作ったデバッグ用。ランキング・順位に入れない
    field :debug, :boolean, default: false
    timestamps(type: :utc_datetime)
  end

  def registration_changeset(user, attrs) do
    %{first: lo, last: hi} = Defs.username_length()

    user
    |> cast(attrs, [:username, :password])
    |> update_change(:username, &String.trim/1)
    |> validate_required([:username, :password], message: "入力してください")
    |> validate_length(:username, min: lo, max: hi, message: "#{lo}〜#{hi}文字にしてください")
    |> validate_format(:username, ~r/^[\p{L}\p{N}_\-]+$/u, message: "文字・数字・_ - だけ使えます")
    |> validate_length(:password, min: Defs.password_min(), message: "#{Defs.password_min()}文字以上にしてください")
    |> unique_constraint(:username, message: "その名前はもう使われています")
    |> hash_password()
  end

  defp hash_password(%{valid?: true, changes: %{password: pw}} = cs) do
    cs |> put_change(:hashed_password, Pbkdf2.hash_pwd_salt(pw)) |> delete_change(:password)
  end

  defp hash_password(cs), do: cs
end

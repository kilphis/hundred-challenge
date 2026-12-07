defmodule Coins.Accounts do
  @moduledoc "ユーザー登録とログイン(名前 + パスワード)。"
  alias Coins.Repo
  alias Coins.Accounts.User

  def get_user(nil), do: nil
  def get_user(id), do: Repo.get(User, id)

  def register(attrs) do
    %User{} |> User.registration_changeset(attrs) |> Repo.insert()
  end

  @doc "デバッグ用: 空いている4桁の数字の名前と適当なパスワードでユーザーを作る(debug: true)"
  def create_debug_user(tries \\ 20) do
    name = Integer.to_string(Enum.random(1000..9999))
    pw = Base.url_encode64(:crypto.strong_rand_bytes(6), padding: false)

    result =
      %User{debug: true}
      |> User.registration_changeset(%{username: name, password: pw})
      |> Repo.insert()

    case result do
      {:ok, user} -> {:ok, user, pw}
      {:error, _} when tries > 1 -> create_debug_user(tries - 1)
      err -> err
    end
  end

  def authenticate(username, password) do
    user = Repo.get_by(User, username: String.trim(username || ""))

    cond do
      user && Pbkdf2.verify_pass(password || "", user.hashed_password) -> {:ok, user}
      user -> {:error, :bad_password}
      # 名前が無いときも同じだけ時間をかける(名前の有無を時間で当てられないように)
      true ->
        Pbkdf2.no_user_verify()
        {:error, :no_user}
    end
  end
end

defmodule CoinsWeb.SessionController do
  @moduledoc "ログイン・新規登録・ログアウト。セッション(署名付きクッキー)に user_id を入れる。"
  use CoinsWeb, :controller
  require Logger
  alias Coins.Accounts

  def new(conn, params) do
    if get_session(conn, :user_id) && Accounts.get_user(get_session(conn, :user_id)) do
      redirect(conn, to: ~p"/")
    else
      render(conn, :new, tab: params["tab"] || "login", errors: [], username: "")
    end
  end

  # 名前の欄に $$$ と入れたら(ログイン・はじめて どちらでも)、デバッグ用ユーザーを作ってログイン
  def create(conn, %{"username" => name} = params), do: maybe_debug(conn, name, params, &login/2)
  def register(conn, %{"username" => name} = params), do: maybe_debug(conn, name, params, &signup/2)

  defp maybe_debug(conn, name, params, normal) do
    if String.trim(name || "") == "$$$" do
      {:ok, user, pw} = Accounts.create_debug_user()
      Logger.info("デバッグ用ユーザー作成 #{user.username} from #{ip(conn)}")

      conn
      |> put_flash(:info, "デバッグ用: 名前 #{user.username} / パスワード #{pw}(ランキングには出ません)")
      |> log_in(user)
    else
      normal.(conn, params)
    end
  end

  defp login(conn, %{"username" => name, "password" => pw}) do
    result = Accounts.authenticate(name, pw)
    Logger.info("ログイン #{inspect(String.trim(name || ""))} #{elem(result, 0)}#{if elem(result, 0) == :error, do: " " <> to_string(elem(result, 1))} from #{ip(conn)}")

    case result do
      {:ok, user} ->
        log_in(conn, user)

      {:error, :no_user} ->
        render(conn, :new, tab: "login", errors: ["「#{String.trim(name)}」という名前は登録されていません"], username: name)

      {:error, :bad_password} ->
        render(conn, :new, tab: "login", errors: ["「#{String.trim(name)}」のパスワードが違います"], username: name)
    end
  end

  defp signup(conn, %{"username" => name, "password" => pw}) do
    case Accounts.register(%{username: name, password: pw}) do
      {:ok, user} ->
        Logger.info("新規登録 #{inspect(user.username)} from #{ip(conn)}")
        log_in(conn, user)

      {:error, cs} ->
        errors = Enum.map(cs.errors, fn {_field, {msg, _}} -> msg end)
        render(conn, :new, tab: "register", errors: errors, username: name)
    end
  end

  def delete(conn, _params) do
    conn |> configure_session(drop: true) |> redirect(to: ~p"/login")
  end

  defp log_in(conn, user) do
    conn
    |> configure_session(renew: true)
    |> put_session(:user_id, user.id)
    |> redirect(to: ~p"/")
  end

  # Cloudflare Tunnel 越しだと remote_ip は 127.0.0.1 になるので、本当の送り元はヘッダから
  defp ip(conn) do
    case get_req_header(conn, "cf-connecting-ip") do
      [ip | _] -> ip
      [] -> conn.remote_ip |> :inet.ntoa() |> to_string()
    end
  end
end

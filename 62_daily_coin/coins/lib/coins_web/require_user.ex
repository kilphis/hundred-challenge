defmodule CoinsWeb.RequireUser do
  @moduledoc "LiveView に入る前に、セッションの user_id からユーザーを読む。いなければ /login へ。"
  use CoinsWeb, :verified_routes
  import Phoenix.LiveView
  import Phoenix.Component

  def on_mount(:default, _params, session, socket) do
    case Coins.Accounts.get_user(session["user_id"]) do
      nil -> {:halt, redirect(socket, to: ~p"/login")}
      user -> {:cont, assign(socket, :user, user)}
    end
  end
end

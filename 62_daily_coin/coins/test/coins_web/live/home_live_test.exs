defmodule CoinsWeb.HomeLiveTest do
  use CoinsWeb.ConnCase
  import Phoenix.LiveViewTest

  # ドラムロールの間は、箱の外(残高・ランキング)からも結果が見えないこと
  test "受け取ってから revealed までは残高が変わらない", %{conn: conn} do
    {:ok, user} = Coins.Accounts.register(%{"username" => "sushi", "password" => "pass1234"})
    conn = Plug.Test.init_test_session(conn, user_id: user.id)
    {:ok, view, _} = live(conn, ~p"/")

    html = view |> element("button[data-claim]") |> render_click()
    assert html =~ ~s(id="reveal")
    assert html =~ ~r/持っているコイン<\/div>\s*<div class="stat-value">0</

    html = render_hook(view, "revealed", %{})
    refute html =~ ~r/持っているコイン<\/div>\s*<div class="stat-value">0</
  end
end

defmodule CoinsWeb.Router do
  use CoinsWeb, :router
  import Phoenix.LiveDashboard.Router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {CoinsWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  # 管理画面はベーシック認証。ADMIN_PASSWORD が無ければ /admin は 404(無いのと同じ)
  pipeline :admin do
    plug :admin_auth
  end

  pipeline :api do
    plug :accepts, ["json"]
  end

  scope "/", CoinsWeb do
    pipe_through :browser

    get "/login", SessionController, :new
    post "/login", SessionController, :create
    post "/register", SessionController, :register
    delete "/logout", SessionController, :delete

    live_session :user, on_mount: CoinsWeb.RequireUser do
      live "/", HomeLive
    end
  end

  # 管理画面: 接続数・メモリ・リクエストの数と、ログ(CoinsWeb.LogsPage)
  scope "/" do
    pipe_through [:browser, :admin]

    live_dashboard "/admin",
      metrics: CoinsWeb.Telemetry,
      additional_pages: [logs: CoinsWeb.LogsPage]
  end

  # 開発モード(./run.sh --develop)のときだけ答える。記録の保存と読み出し
  scope "/devkit", CoinsWeb do
    pipe_through :api
    get "/dev.js", DevkitController, :script
    post "/save", DevkitController, :save
    get "/log/:name", DevkitController, :log
  end

  defp admin_auth(conn, _opts) do
    case System.get_env("ADMIN_PASSWORD") do
      pw when pw in [nil, ""] -> conn |> send_resp(404, "not found") |> halt()
      pw -> Plug.BasicAuth.basic_auth(conn, username: "admin", password: pw)
    end
  end
end

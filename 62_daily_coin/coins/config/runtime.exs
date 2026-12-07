import Config

# config/runtime.exs is executed for all environments, including
# during releases. It is executed after compilation and before the
# system starts, so it is typically used to load production configuration
# and secrets from environment variables or elsewhere. Do not define
# any compile-time configuration in here, as it won't be applied.
# The block below contains prod specific runtime configuration.

# ## Using releases
#
# If you use `mix release`, you need to explicitly enable the server
# by passing the PHX_SERVER=true when you start it:
#
#     PHX_SERVER=true bin/coins start
#
# Alternatively, you can use `mix phx.gen.release` to generate a `bin/server`
# script that automatically sets the env var above.
if System.get_env("PHX_SERVER") do
  config :coins, CoinsWeb.Endpoint, server: true
end

config :coins, CoinsWeb.Endpoint, http: [port: String.to_integer(System.get_env("PORT", "4000"))]

if config_env() == :dev do
  # Reload browser tabs when matching files change.
  config :coins, CoinsWeb.Endpoint,
    live_reload: [
      web_console_logger: true,
      patterns: [
        # Static assets, except user uploads
        ~r"priv/static/(?!uploads/).*\.(js|css|png|jpeg|jpg|gif|svg)$"E,
        # Router, Controllers, LiveViews and LiveComponents
        ~r"lib/coins_web/router\.ex$"E,
        ~r"lib/coins_web/(controllers|live|components)/.*\.(ex|heex)$"E
      ]
    ]
end

if config_env() == :prod do
  # 本番の DB は Neon(Postgres)。接続文字列は coins/.secret の DATABASE_URL。
  # URL の ?sslmode=...&channel_binding=... は Ecto が文字列のまま渡してしまうので外し、下で指定し直す
  database_url =
    System.get_env("DATABASE_URL") ||
      raise """
      environment variable DATABASE_URL is missing.
      Neon Console の Connect でコピーした postgresql://... を coins/.secret に DATABASE_URL=... で書く
      """

  config :coins, Coins.Repo,
    url: database_url |> URI.parse() |> Map.put(:query, nil) |> URI.to_string(),
    ssl: true,
    channel_binding: :require,
    # Neon の -pooler(PgBouncer)越しでも動くように、名前付きの準備済み文を使わない
    prepare: :unnamed,
    pool_size: String.to_integer(System.get_env("POOL_SIZE") || "2"),
    # 既定では1秒ごとに空いた接続へ ping(SELECT 1)を送り、Neon が5分の無活動で眠れなくなる。
    # Neon の案内どおり24時間に延ばす。眠ったあと最初の1回は切れた接続に当たって失敗しうるが、
    # LiveView は自動でつなぎ直すので、画面が一瞬リロードされるだけで済む
    idle_interval: :timer.hours(24),
    # TCP の keepalive はクエリではないので Neon を起こさず、途中の機器に接続を切られにくくする
    socket_options: [keepalive: true],
    # 眠っている Neon を起こすぶん(数百ms〜数秒)と、海外の DB までの往復を待てるように長めに
    connect_timeout: 15_000,
    queue_target: 2_000

  # The secret key base is used to sign/encrypt cookies and other secrets.
  # A default value is used in config/dev.exs and config/test.exs but you
  # want to use a different value for prod and you most likely don't want
  # to check this value into version control, so we use an environment
  # variable instead.
  secret_key_base =
    System.get_env("SECRET_KEY_BASE") ||
      raise """
      environment variable SECRET_KEY_BASE is missing.
      You can generate one by calling: mix phx.gen.secret
      """

  # Gigalixir では GIGALIXIR_APP_NAME が自動で入る。無ければ Mac + Cloudflare Tunnel(./run.sh --public)
  # 中身は Gigalixir のアプリ名ではなくリリース名("coins")なので、URL には使えない。
  # 公開 URL のホストは deploy.sh --setup が PHX_HOST として設定欄に入れる
  cloud? = System.get_env("GIGALIXIR_APP_NAME") != nil
  host = System.get_env("PHX_HOST") || "example.com"

  config :coins, :dns_cluster_query, System.get_env("DNS_CLUSTER_QUERY")

  config :coins, CoinsWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://bandit.hexdocs.pm/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      # Mac: Cloudflare Tunnel が同じ Mac から来るだけなので、外(LAN)には開けない
      # Gigalixir: 前に立つロードバランサから来るので、全部の口で待つ
      ip: if(cloud?, do: {0, 0, 0, 0}, else: {127, 0, 0, 1})
    ],
    # Mac: トンネルの URL(*.trycloudflare.com)は起動ごとに変わるので、来た Host と比べる
    # Gigalixir: URL は固定なので、その URL から来た WebSocket だけ通す
    check_origin: if(cloud?, do: ["https://#{host}"], else: :conn),
    secret_key_base: secret_key_base

  # Gigalixir のリリースは PHX_SERVER を付けずに起動するので、ここで Web サーバーを有効にする
  if cloud?, do: config(:coins, CoinsWeb.Endpoint, server: true)

  # ## SSL Support
  #
  # To get SSL working, you will need to add the `https` key
  # to your endpoint configuration:
  #
  #     config :coins, CoinsWeb.Endpoint,
  #       https: [
  #         ...,
  #         port: 443,
  #         cipher_suite: :strong,
  #         keyfile: System.get_env("SOME_APP_SSL_KEY_PATH"),
  #         certfile: System.get_env("SOME_APP_SSL_CERT_PATH")
  #       ]
  #
  # The `cipher_suite` is set to `:strong` to support only the
  # latest and more secure SSL ciphers. This means old browsers
  # and clients may not be supported. You can set it to
  # `:compatible` for wider support.
  #
  # `:keyfile` and `:certfile` expect an absolute path to the key
  # and cert in disk or a relative path inside priv, for example
  # "priv/ssl/server.key". For all supported SSL configuration
  # options, see https://plug.hexdocs.pm/Plug.SSL.html#configure/1
  #
  # We also recommend setting `force_ssl` in your config/prod.exs,
  # ensuring no data is ever sent via http, always redirecting to https:
  #
  #     config :coins, CoinsWeb.Endpoint,
  #       force_ssl: [hsts: true]
  #
  # Check `Plug.SSL` for all available options in `force_ssl`.
end

# 開発モード: ./run.sh --develop(DEVELOP=1)で、操作の記録とメモ欄を出す
config :coins, develop: System.get_env("DEVELOP") == "1"

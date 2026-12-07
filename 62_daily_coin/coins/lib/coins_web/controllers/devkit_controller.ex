defmodule CoinsWeb.DevkitController do
  @moduledoc """
  開発モードの受け口。DEVELOP=1 のときだけ答える(それ以外は 404)。
  - GET  /devkit/dev.js     … 共通の道具 70_hundred_challenge/_devkit/dev.js をそのまま返す
  - POST /devkit/save       … 記録(JSON)を 62_daily_coin/feedback/<id>.json に保存
  - GET  /devkit/log/:name  … 保存した記録を返す(再生用)
  パスは起動したフォルダ(coins/)から相対で決める。フォルダ名が変わっても動くように。
  """
  use CoinsWeb, :controller

  plug :only_when_develop

  def script(conn, _params) do
    conn
    |> put_resp_content_type("text/javascript")
    |> send_file(200, Path.expand("../../_devkit/dev.js", File.cwd!()))
  end

  def save(conn, %{"id" => id} = params) do
    File.mkdir_p!(feedback_dir())
    File.write!(path_for(id), Jason.encode_to_iodata!(params, pretty: true))
    json(conn, %{ok: true, file: Path.relative_to(path_for(id), Path.expand("..", File.cwd!()))})
  end

  def log(conn, %{"name" => name}) do
    path = path_for(name)

    if File.exists?(path),
      do: conn |> put_resp_content_type("application/json") |> send_file(200, path),
      else: conn |> put_status(404) |> json(%{error: "no such log"})
  end

  defp feedback_dir, do: Path.expand("../feedback", File.cwd!())

  # 名前は英数字と _ - だけにして、フォルダの外を指せないようにする
  defp path_for(name) do
    safe = name |> to_string() |> String.replace(~r/\.json$/, "") |> String.replace(~r/[^A-Za-z0-9_\-]/, "")
    Path.join(feedback_dir(), safe <> ".json")
  end

  defp only_when_develop(conn, _opts) do
    if Application.get_env(:coins, :develop),
      do: conn,
      else: conn |> send_resp(404, "not found") |> halt()
  end
end

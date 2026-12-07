defmodule Coins.LogBuffer do
  @moduledoc """
  ログの最新 #{1000} 行をメモリ(ETS)に溜める。管理画面(/admin の「ログ」)が読む。
  Erlang の :logger にハンドラとして足すので、Phoenix のリクエストのログも
  アプリの Logger.info もここに入る。再起動すると消える(ファイルには書かない)。
  """
  use GenServer

  @table __MODULE__
  @max 1000

  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)

  @impl GenServer
  def init(nil) do
    :ets.new(@table, [:ordered_set, :public, :named_table, write_concurrency: true])
    :logger.add_handler(:coins_log_buffer, __MODULE__, %{level: :info})
    {:ok, nil}
  end

  @doc "新しい順の行のリスト。%{id, time, level, message}"
  def rows do
    if :ets.whereis(@table) == :undefined,
      do: [],
      else: :ets.tab2list(@table) |> Enum.reverse() |> Enum.map(&elem(&1, 1))
  end

  # ---- :logger ハンドラ(ログを出したプロセスの中で呼ばれる) ----

  def log(%{level: level, meta: meta} = event, _config) do
    if :ets.whereis(@table) != :undefined do
      id = :erlang.unique_integer([:monotonic, :positive])
      time = meta |> Map.get(:time, :os.system_time(:microsecond)) |> format_time()
      :ets.insert(@table, {id, %{id: id, time: time, level: level, message: message(event)}})
      if :ets.info(@table, :size) > @max, do: :ets.delete(@table, :ets.first(@table))
    end

    :ok
  end

  @formatter Logger.Formatter.new(format: "$message", colors: [enabled: false])

  defp message(event) do
    {mod, cfg} = @formatter
    event |> mod.format(cfg) |> IO.chardata_to_string() |> String.trim()
  rescue
    _ -> inspect(event.msg)
  end

  # 日本時間で表示する
  defp format_time(us) do
    us
    |> DateTime.from_unix!(:microsecond)
    |> DateTime.add(9 * 3600)
    |> Calendar.strftime("%m-%d %H:%M:%S")
  end
end

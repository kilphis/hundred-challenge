defmodule CoinsWeb.LogsPage do
  @moduledoc "管理画面(/admin)の「ログ」タブ。Coins.LogBuffer の中身を新しい順に出す。右上の更新間隔で自動更新、検索欄で絞り込み。"
  use Phoenix.LiveDashboard.PageBuilder, refresher?: true

  @impl true
  def menu_link(_, _), do: {:ok, "ログ"}

  @impl true
  def render(assigns) do
    ~H"""
    <.live_table
      id="logs-table"
      dom_id="logs-table"
      page={@page}
      title="ログ(新しい順・最新1000行)"
      row_fetcher={&fetch/2}
      rows_name="行"
      default_sort_by={:id}
    >
      <:col field={:id} header="#" sortable={:desc} :let={r}>{rem(r.id, 100_000)}</:col>
      <:col field={:time} header="時刻(JST)" />
      <:col field={:level} header="レベル" />
      <:col field={:message} header="内容" :let={r}>
        <span style="white-space: pre-wrap; font-family: monospace;">{r.message}</span>
      </:col>
    </.live_table>
    """
  end

  defp fetch(%{search: search, sort_dir: dir, limit: limit}, _node) do
    rows = Coins.LogBuffer.rows()

    rows =
      if search in [nil, ""],
        do: rows,
        else: Enum.filter(rows, &String.contains?(String.downcase(&1.message), String.downcase(search)))

    rows = if dir == :asc, do: Enum.reverse(rows), else: rows
    {Enum.take(rows, limit), length(rows)}
  end
end

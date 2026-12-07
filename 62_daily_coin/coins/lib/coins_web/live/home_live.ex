defmodule CoinsWeb.HomeLive do
  @moduledoc """
  ログイン後の画面。今日のコインを受け取るボタン・自分の残高と順位・ランキング・履歴。
  誰かが受け取ると PubSub で全員のランキングが書き換わる。
  """
  use CoinsWeb, :live_view
  alias Coins.{Accounts, Daily, Defs}
  alias CoinsWeb.Presence

  def mount(_params, _session, socket) do
    if connected?(socket) do
      Phoenix.PubSub.subscribe(Coins.PubSub, Daily.topic())
      Phoenix.PubSub.subscribe(Coins.PubSub, Presence.topic())
      Presence.track_user(socket.assigns.user)
      arm_new_day()
    end

    {:ok,
     socket
     |> assign(rolling: false, page_title: "ホーム", online: Presence.online())
     |> load()}
  end

  # 0 時を過ぎたら、開いたままでも次の日のボタンに戻す
  defp arm_new_day, do: Process.send_after(self(), :new_day, Daily.ms_until_tomorrow() + 1_000)

  defp load(socket) do
    user = Accounts.get_user(socket.assigns.user.id)

    assign(socket,
      user: user,
      today: Daily.today_claim(user.id),
      rank: Daily.rank_of(user),
      ranking: Daily.ranking(),
      history: Daily.history(user.id)
    )
  end

  def handle_event("claim", params, socket) do
    case Daily.claim(socket.assigns.user, params["tier"]) do
      # ここでは load() しない。残高・順位・ランキング・履歴から結果が先に見えてしまうので、
      # 箱に結果を出し終えた JS から "revealed" が来たときに読み直す
      {:ok, %{tier: t, amount: n}} ->
        {:noreply,
         socket
         |> assign(rolling: true)
         |> push_event("rolled", %{tier: t.id, name: t.name, amount: n, sound: t.sound})}

      {:error, :already} ->
        {:noreply,
         socket |> load() |> put_flash(:error, "今日はもう受け取りました") |> push_event("denied", %{})}
    end
  end

  # 結果を出し終えたら、残高・順位・ランキング・履歴をまとめて新しくする
  def handle_event("revealed", _params, socket), do: {:noreply, load(socket)}

  # 引いている最中は読み直さない(自分の受け取りの知らせもここに来る)。"revealed" でまとめて読む
  def handle_info(:ranking_changed, %{assigns: %{rolling: true}} = socket), do: {:noreply, socket}
  def handle_info(:ranking_changed, socket), do: {:noreply, load(socket)}

  # 誰かが開いた・閉じたら、いまいる人を数え直す
  def handle_info(%Phoenix.Socket.Broadcast{event: "presence_diff"}, socket),
    do: {:noreply, assign(socket, online: Presence.online())}

  def handle_info(:new_day, socket) do
    arm_new_day()
    {:noreply, socket |> assign(rolling: false) |> load()}
  end

  defp tier_name(id), do: (Daily.tier(id) || %{name: id}).name

  defp tier_badge("super"), do: "badge-warning"
  defp tier_badge("rare"), do: "badge-info"
  defp tier_badge(_), do: "badge-neutral"

  defp tier_btn("super"), do: "btn-warning"
  defp tier_btn("rare"), do: "btn-info"
  defp tier_btn(_), do: "btn-neutral"

  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} user={@user}>
      <section
        id="gacha"
        phx-hook=".Gacha"
        data-roll-sound={Defs.roll_sound()}
        data-error-sound={Defs.error_sound()}
        class="card bg-base-200 shadow-sm"
      >
        <div class="card-body items-center text-center gap-3 min-h-56 justify-center">
          <%= cond do %>
            <% @rolling -> %>
              <div id="reveal" phx-update="ignore" class="reveal">
                <div class="reveal-wait">……</div>
              </div>
            <% @today -> %>
              <p class="text-base-content/70">今日はもう受け取りました</p>
              <span class={["badge badge-lg", tier_badge(@today.tier)]}>{tier_name(@today.tier)}</span>
              <p class="text-4xl font-bold">+{@today.amount} 枚</p>
              <p class="text-sm text-base-content/60">次は 0 時から</p>
            <% true -> %>
              <p class="text-base-content/70">今日のぶんがまだあります</p>
              <button :if={!@user.debug} data-claim phx-click="claim" class="btn btn-primary btn-xl">
                今日のコインを受け取る
              </button>
              <%!-- デバッグ用ユーザーは等級を選んで引く --%>
              <div :if={@user.debug} class="flex flex-wrap justify-center gap-2">
                <span class="badge badge-warning self-center">デバッグ</span>
                <button
                  :for={t <- Defs.tiers()}
                  data-claim
                  phx-click="claim"
                  phx-value-tier={t.id}
                  class={["btn btn-lg", tier_btn(t.id)]}
                >
                  {t.name}
                </button>
              </div>
          <% end %>
        </div>
      </section>

      <section class="stats stats-horizontal shadow-sm w-full bg-base-200">
        <div class="stat">
          <div class="stat-title">持っているコイン</div>
          <div class="stat-value">{@user.coins}</div>
        </div>
        <div class="stat">
          <div class="stat-title">順位</div>
          <div class="stat-value">{if @rank, do: "#{@rank} 位", else: "デバッグ"}</div>
        </div>
      </section>

      <section id="online">
        <h2 class="text-lg font-bold mb-2">いまいる人 <span class="text-base-content/60 text-sm">{length(@online)} 人</span></h2>
        <div class="flex flex-wrap gap-2">
          <span
            :for={o <- @online}
            class={["badge badge-lg gap-1", if(o.id == @user.id, do: "badge-primary", else: "badge-secondary"), o.debug && "badge-outline"]}
          >
            <span class="online-dot"></span>{o.username}<span :if={o.debug} class="text-xs opacity-70">(デバッグ)</span>
          </span>
        </div>
      </section>

      <section>
        <h2 class="text-lg font-bold mb-2">ランキング</h2>
        <table class="table table-zebra bg-base-200 rounded-box">
          <tbody>
            <tr :for={{r, i} <- Enum.with_index(@ranking, 1)} class={[r.id == @user.id && "font-bold text-primary"]}>
              <td class="w-12 text-right">{i}</td>
              <td>{r.username}</td>
              <td class="text-right">{r.coins} 枚</td>
            </tr>
          </tbody>
        </table>
      </section>

      <section>
        <h2 class="text-lg font-bold mb-2">これまでの受け取り</h2>
        <p :if={@history == []} class="text-base-content/60">まだありません</p>
        <ul class="list bg-base-200 rounded-box">
          <li :for={c <- @history} class="list-row items-center">
            <span class="tabular-nums">{Calendar.strftime(c.day, "%m/%d")}</span>
            <span class={["badge", tier_badge(c.tier)]}>{tier_name(c.tier)}</span>
            <span class="text-right">+{c.amount} 枚</span>
          </li>
        </ul>
      </section>
    </Layouts.app>

    <script :type={Phoenix.LiveView.ColocatedHook} name=".Gacha">
      // 押したらドラムロール → 鳴り終わったら(鳴らせなくても約2.4秒で)等級と枚数を出して等級の音
      export default {
        mounted() {
          const play = (name) => {
            const a = new Audio(`/sfx/${name}.wav`)
            a.play().catch(() => {})
            return a
          }
          this.el.addEventListener("click", (e) => {
            if (e.target.closest("[data-claim]")) this.roll = play(this.el.dataset.rollSound)
          })
          this.handleEvent("rolled", ({tier, name, amount, sound}) => {
            let done = false
            const show = () => {
              if (done) return
              done = true
              this.pushEvent("revealed", {})
              const box = document.getElementById("reveal")
              if (!box) return
              box.dataset.tier = tier
              box.innerHTML = ""
              const t = document.createElement("div")
              t.className = "reveal-tier"
              t.textContent = name
              const n = document.createElement("div")
              n.className = "reveal-amount"
              n.textContent = `+${amount} 枚`
              box.append(t, n)
              play(sound)
              window.coinRain?.(tier)
            }
            this.roll?.addEventListener("ended", show, {once: true})
            setTimeout(show, 2500)
          })
          this.handleEvent("denied", () => play(this.el.dataset.errorSound))
        }
      }
    </script>
    """
  end
end

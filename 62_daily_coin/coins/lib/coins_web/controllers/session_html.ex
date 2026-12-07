defmodule CoinsWeb.SessionHTML do
  use CoinsWeb, :html

  def new(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <div class="card bg-base-200 shadow-sm">
        <div class="card-body gap-4">
          <p class="text-center text-base-content/70">1日1回ログインすると、コインがもらえます</p>

          <div role="tablist" class="tabs tabs-box self-center">
            <a href={~p"/login?tab=login"} role="tab" class={["tab", @tab == "login" && "tab-active"]}>
              ログイン
            </a>
            <a href={~p"/login?tab=register"} role="tab" class={["tab", @tab == "register" && "tab-active"]}>
              はじめて
            </a>
          </div>

          <div :if={@errors != []} role="alert" class="alert alert-error alert-soft">
            <ul>
              <li :for={e <- @errors}>{e}</li>
            </ul>
          </div>

          <.form
            for={%{}}
            action={if @tab == "login", do: ~p"/login", else: ~p"/register"}
            class="flex flex-col gap-3"
          >
            <label class="floating-label">
              <span>名前</span>
              <input
                type="text"
                name="username"
                value={@username}
                placeholder="名前"
                class="input input-lg w-full"
                autocomplete="username"
                required
                autofocus
              />
            </label>
            <label class="floating-label">
              <span>パスワード</span>
              <input
                type="password"
                name="password"
                placeholder="パスワード"
                class="input input-lg w-full"
                autocomplete={if @tab == "login", do: "current-password", else: "new-password"}
              />
            </label>
            <button type="submit" class="btn btn-primary btn-lg">
              {if @tab == "login", do: "ログイン", else: "登録してはじめる"}
            </button>
          </.form>
        </div>
      </div>
    </Layouts.app>
    """
  end
end

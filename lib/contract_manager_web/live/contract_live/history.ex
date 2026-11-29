defmodule ContractManagerWeb.ContractLive.History do
  use ContractManagerWeb, :live_view

  alias ContractManager.Contracts

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    with {:ok, contract} <- Contracts.fetch_contract(socket.assigns.current_scope, id),
         {:ok, versions} <- Contracts.list_versions(socket.assigns.current_scope, id, limit: 51) do
      {versions, has_more?} = page(versions)

      {:ok,
       socket
       |> assign(:page_title, "Histórico · #{contract.name}")
       |> assign(:contract, contract)
       |> assign(:has_more?, has_more?)
       |> assign(:next_version, next_version(versions))
       |> stream(:versions, versions)}
    else
      _ ->
        {:ok,
         socket
         |> put_flash(:error, "Contrato não encontrado.")
         |> push_navigate(to: ~p"/contracts")}
    end
  end

  @impl true
  def handle_event("load-more", _params, socket) do
    opts = [limit: 51, before_version: socket.assigns.next_version]

    {:ok, versions} =
      Contracts.list_versions(socket.assigns.current_scope, socket.assigns.contract.id, opts)

    {versions, has_more?} = page(versions)

    {:noreply,
     socket
     |> assign(:has_more?, has_more?)
     |> assign(:next_version, next_version(versions))
     |> stream(:versions, versions)}
  end

  defp page(versions), do: {Enum.take(versions, 50), length(versions) > 50}
  defp next_version(versions), do: versions |> List.last() |> then(&(&1 && &1.version_number))

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <section id="contract-history" class="mx-auto max-w-4xl space-y-8">
        <div>
          <.link
            navigate={~p"/contracts/#{@contract.id}"}
            class="mb-5 inline-flex items-center gap-2 text-xs font-bold text-slate-500 transition hover:text-slate-950"
          >
            <.icon name="hero-arrow-left" class="size-4" /> Voltar ao contrato
          </.link>
          <p class="text-xs font-bold uppercase tracking-[0.2em] text-cyan-700">Linha do tempo</p>
          <div class="mt-2 flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
            <div>
              <h1 class="text-3xl font-bold tracking-tight text-slate-950">Histórico de versões</h1>
              <p class="mt-2 text-sm text-slate-500">{@contract.name}</p>
            </div>
            <.link
              navigate={~p"/contracts/#{@contract.id}/compare"}
              class="inline-flex items-center gap-2 rounded-xl border border-slate-200 bg-white px-4 py-2.5 text-sm font-bold text-slate-700"
            >
              <.icon name="hero-arrows-right-left" class="size-4" /> Comparar versões
            </.link>
          </div>
        </div>

        <div
          id="versions"
          phx-update="stream"
          class="relative space-y-5 before:absolute before:bottom-6 before:left-[1.15rem] before:top-6 before:w-px before:bg-slate-200 sm:before:left-[1.4rem]"
        >
          <article
            :for={{id, version} <- @streams.versions}
            id={id}
            class="relative grid grid-cols-[2.4rem_1fr] gap-4 sm:grid-cols-[3rem_1fr]"
          >
            <div class="relative z-10 mt-5 grid size-9 place-items-center rounded-full border-4 border-slate-50 bg-slate-900 text-white sm:size-11">
              <.icon name="hero-code-bracket" class="size-4" />
            </div>
            <div class="rounded-2xl border border-slate-200 bg-white p-5 shadow-sm transition hover:border-cyan-200 hover:shadow-lg hover:shadow-slate-900/5">
              <div class="flex flex-col gap-4 sm:flex-row sm:items-start sm:justify-between">
                <div>
                  <div class="flex flex-wrap items-center gap-2">
                    <span class="text-sm font-extrabold text-slate-950">
                      v{version.version_number}
                    </span>
                    <span class="font-mono text-xs font-semibold text-cyan-700">
                      {short_hash(version.version_hash)}
                    </span>
                    <span
                      :if={version.id == @contract.current_version_id}
                      class="rounded-full bg-emerald-100 px-2 py-0.5 text-[10px] font-bold uppercase tracking-wider text-emerald-800"
                    >
                      Atual
                    </span>
                  </div>
                  <h2 class="mt-2 font-semibold text-slate-800">
                    {version.message || "Alteração sem mensagem"}
                  </h2>
                  <p class="mt-2 text-xs text-slate-400">
                    {version.author_email} · {format_datetime(version.inserted_at)}
                  </p>
                  <p class="mt-2 font-mono text-[10px] text-slate-400">
                    parent: {short_hash(version.parent_version_hash)}
                  </p>
                </div>
                <div class="flex shrink-0 flex-wrap gap-2">
                  <.link
                    id={"show-version-#{version.id}"}
                    navigate={~p"/contracts/#{@contract.id}/versions/#{version.id}"}
                    class="rounded-lg border border-slate-200 px-3 py-2 text-xs font-bold text-slate-600 hover:bg-slate-50"
                  >
                    Visualizar
                  </.link>
                  <.link
                    :if={version.parent_version_id}
                    id={"compare-parent-#{version.id}"}
                    navigate={
                      ~p"/contracts/#{@contract.id}/compare?from=#{version.parent_version_id}&to=#{version.id}"
                    }
                    class="rounded-lg border border-slate-200 px-3 py-2 text-xs font-bold text-slate-600 hover:bg-slate-50"
                  >
                    Comparar com parent
                  </.link>
                </div>
              </div>
            </div>
          </article>
        </div>
        <div :if={@has_more?} class="text-center">
          <button
            id="load-more-versions"
            type="button"
            phx-click="load-more"
            class="rounded-xl border border-slate-200 bg-white px-5 py-3 text-sm font-bold text-slate-700 transition hover:border-cyan-300"
          >
            Carregar versões anteriores
          </button>
        </div>
      </section>
    </Layouts.app>
    """
  end
end

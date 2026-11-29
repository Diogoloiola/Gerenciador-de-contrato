defmodule ContractManagerWeb.ContractLive.Index do
  use ContractManagerWeb, :live_view

  alias ContractManager.Contracts

  @impl true
  def mount(_params, _session, socket) do
    {:ok, contracts} = Contracts.list_contracts(socket.assigns.current_scope)

    {:ok,
     socket
     |> assign(:page_title, "Contratos")
     |> assign(:can_create?, Contracts.allowed?(socket.assigns.current_scope, :create))
     |> assign(:contracts_empty?, contracts == [])
     |> stream(:contracts, contracts)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <section id="contracts-index" class="space-y-8">
        <div class="flex flex-col gap-5 sm:flex-row sm:items-end sm:justify-between">
          <div>
            <p class="mb-2 text-xs font-bold uppercase tracking-[0.2em] text-cyan-700">
              Documentos versionados
            </p>
            <h1 class="text-3xl font-bold tracking-tight text-slate-950 sm:text-4xl">Contratos</h1>
            <p class="mt-2 max-w-2xl text-sm leading-6 text-slate-500">
              Cada alteração cria um snapshot imutável, rastreável e comparável.
            </p>
          </div>
          <.link
            :if={@can_create?}
            id="new-contract-button"
            navigate={~p"/contracts/new"}
            class="inline-flex items-center justify-center gap-2 rounded-xl bg-slate-950 px-5 py-3 text-sm font-bold text-white shadow-lg shadow-slate-950/10 transition hover:-translate-y-0.5 hover:bg-cyan-800"
          >
            <.icon name="hero-plus" class="size-4" /> Novo contrato
          </.link>
        </div>

        <div id="contracts" phx-update="stream" class="grid gap-4">
          <div
            id="contracts-empty"
            class="hidden only:grid place-items-center rounded-3xl border border-dashed border-slate-300 bg-white/70 px-6 py-20 text-center"
          >
            <span class="grid size-14 place-items-center rounded-2xl bg-slate-100 text-slate-400">
              <.icon name="hero-document-plus" class="size-7" />
            </span>
            <h2 class="mt-5 text-lg font-bold text-slate-900">Nenhum contrato ainda</h2>
            <p class="mt-1 text-sm text-slate-500">
              Crie o primeiro documento para iniciar o histórico.
            </p>
          </div>
          <article
            :for={{id, contract} <- @streams.contracts}
            id={id}
            class="group grid gap-5 rounded-2xl border border-slate-200 bg-white p-5 shadow-sm transition hover:-translate-y-0.5 hover:border-cyan-200 hover:shadow-xl hover:shadow-slate-900/5 md:grid-cols-[1fr_auto] md:items-center"
          >
            <div class="min-w-0">
              <div class="flex flex-wrap items-center gap-2">
                <span class={[
                  "rounded-full px-2.5 py-1 text-[10px] font-bold uppercase tracking-wider",
                  contract.status == :active && "bg-emerald-100 text-emerald-800",
                  contract.status == :draft && "bg-amber-100 text-amber-800",
                  contract.status == :archived && "bg-slate-100 text-slate-600"
                ]}>
                  {status_label(contract.status)}
                </span>
                <span class="font-mono text-xs font-semibold text-slate-400">
                  v{contract.version_number} · {short_hash(contract.version_hash)}
                </span>
              </div>
              <h2 class="mt-3 truncate text-lg font-bold tracking-tight text-slate-950">
                {contract.name}
              </h2>
              <p class="mt-1 truncate text-sm text-slate-500">
                {contract.message || "Alteração sem mensagem"}
              </p>
              <p class="mt-3 text-xs text-slate-400">
                {contract.author_email} · {format_datetime(contract.updated_at)}
              </p>
            </div>
            <div class="flex flex-wrap gap-2">
              <.link
                id={"show-contract-#{contract.id}"}
                navigate={~p"/contracts/#{contract.id}"}
                class="rounded-lg border border-slate-200 px-3 py-2 text-xs font-bold text-slate-700 transition hover:bg-slate-50"
              >
                Visualizar
              </.link>
              <.link
                id={"history-contract-#{contract.id}"}
                navigate={~p"/contracts/#{contract.id}/history"}
                class="rounded-lg border border-slate-200 px-3 py-2 text-xs font-bold text-slate-700 transition hover:bg-slate-50"
              >
                Histórico
              </.link>
              <.link
                id={"compare-contract-#{contract.id}"}
                navigate={~p"/contracts/#{contract.id}/compare"}
                class="rounded-lg border border-slate-200 px-3 py-2 text-xs font-bold text-slate-700 transition hover:bg-slate-50"
              >
                Comparar
              </.link>
            </div>
          </article>
        </div>
      </section>
    </Layouts.app>
    """
  end
end

defmodule ContractManagerWeb.ContractLive.VersionShow do
  use ContractManagerWeb, :live_view

  alias ContractManager.Contracts

  @impl true
  def mount(%{"id" => contract_id, "version_id" => version_id}, _session, socket) do
    with {:ok, contract} <- Contracts.fetch_contract(socket.assigns.current_scope, contract_id),
         {:ok, version} <-
           Contracts.fetch_version(socket.assigns.current_scope, contract_id, version_id) do
      {:ok,
       socket
       |> assign(:page_title, "v#{version.version_number} · #{contract.name}")
       |> assign(:contract, contract)
       |> assign(:version, version)
       |> assign(:can_restore?, Contracts.allowed?(socket.assigns.current_scope, :restore))}
    else
      _ ->
        {:ok,
         socket
         |> put_flash(:error, "Versão não encontrada.")
         |> push_navigate(to: ~p"/contracts")}
    end
  end

  @impl true
  def handle_event("restore", _params, socket) do
    attrs = %{base_version_id: socket.assigns.contract.current_version_id}

    case Contracts.restore_version(
           socket.assigns.current_scope,
           socket.assigns.contract.id,
           socket.assigns.version.id,
           attrs
         ) do
      {:ok, version} ->
        {:noreply,
         socket
         |> put_flash(:info, "Conteúdo restaurado como v#{version.version_number}.")
         |> push_navigate(to: ~p"/contracts/#{socket.assigns.contract.id}")}

      {:error, {:conflict, _}} ->
        {:noreply,
         put_flash(socket, :error, "O contrato mudou. Recarregue a página antes de restaurar.")}

      {:error, :unchanged} ->
        {:noreply,
         put_flash(socket, :info, "Esta versão já possui o mesmo conteúdo da versão atual.")}

      _ ->
        {:noreply, put_flash(socket, :error, "Não foi possível restaurar esta versão.")}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <section id="version-show" class="space-y-7">
        <div class="flex flex-col gap-5 lg:flex-row lg:items-end lg:justify-between">
          <div>
            <.link
              navigate={~p"/contracts/#{@contract.id}/history"}
              class="mb-5 inline-flex items-center gap-2 text-xs font-bold text-slate-500 hover:text-slate-950"
            >
              <.icon name="hero-arrow-left" class="size-4" /> Histórico
            </.link>
            <p class="text-xs font-bold uppercase tracking-[0.2em] text-cyan-700">
              Snapshot imutável
            </p>
            <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">
              v{@version.version_number} · {short_hash(@version.version_hash)}
            </h1>
            <p class="mt-2 text-sm text-slate-500">{@contract.name}</p>
          </div>
          <div class="flex flex-wrap gap-2">
            <.link
              id="download-version-docx"
              href={~p"/contracts/#{@contract.id}/versions/#{@version.id}/document"}
              class="inline-flex items-center gap-2 rounded-xl border border-slate-200 bg-white px-4 py-2.5 text-sm font-bold text-slate-700"
            >
              <.icon name="hero-arrow-down-tray" class="size-4" /> Baixar DOCX
            </.link>
            <.link
              :if={@version.parent_version_id}
              navigate={
                ~p"/contracts/#{@contract.id}/compare?from=#{@version.parent_version_id}&to=#{@version.id}"
              }
              class="inline-flex items-center gap-2 rounded-xl border border-slate-200 bg-white px-4 py-2.5 text-sm font-bold text-slate-700"
            >
              <.icon name="hero-arrows-right-left" class="size-4" /> Comparar com parent
            </.link>
            <button
              :if={@can_restore? && @version.id != @contract.current_version_id}
              id="restore-version-button"
              type="button"
              phx-click="restore"
              data-confirm="Criar uma nova versão com o conteúdo deste snapshot?"
              class="inline-flex items-center gap-2 rounded-xl bg-slate-950 px-4 py-2.5 text-sm font-bold text-white hover:bg-cyan-800"
            >
              <.icon name="hero-arrow-path" class="size-4" /> Usar como base
            </button>
          </div>
        </div>

        <div class="grid gap-px overflow-hidden rounded-2xl border border-slate-200 bg-slate-200 sm:grid-cols-2 lg:grid-cols-4">
          <div class="bg-white p-4">
            <p class="text-[10px] font-bold uppercase tracking-wider text-slate-400">Autor</p>
            <p class="mt-1 truncate text-xs font-semibold text-slate-700">{@version.author.email}</p>
          </div>
          <div class="bg-white p-4">
            <p class="text-[10px] font-bold uppercase tracking-wider text-slate-400">Data</p>
            <p class="mt-1 text-xs font-semibold text-slate-700">
              {format_datetime(@version.inserted_at)}
            </p>
          </div>
          <div class="bg-white p-4">
            <p class="text-[10px] font-bold uppercase tracking-wider text-slate-400">Content hash</p>
            <p class="mt-1 font-mono text-xs font-semibold text-slate-700">
              {short_hash(@version.content_hash)}
            </p>
          </div>
          <div class="bg-white p-4">
            <p class="text-[10px] font-bold uppercase tracking-wider text-slate-400">Parent</p>
            <p class="mt-1 font-mono text-xs font-semibold text-slate-700">
              {short_hash(@version.parent_version && @version.parent_version.version_hash)}
            </p>
          </div>
        </div>

        <div
          id="version-message"
          class="rounded-2xl border border-slate-200 bg-white px-6 py-4 shadow-sm sm:px-10"
        >
          <div>
            <p class="text-xs font-bold uppercase tracking-wider text-slate-400">Mensagem</p>
            <p class="mt-1 text-sm font-semibold text-slate-700">
              {@version.message || "Alteração sem mensagem"}
            </p>
          </div>
        </div>
      </section>
    </Layouts.app>
    """
  end
end

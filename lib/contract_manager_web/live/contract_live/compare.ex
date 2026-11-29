defmodule ContractManagerWeb.ContractLive.Compare do
  use ContractManagerWeb, :live_view

  alias ContractManager.Contracts
  alias Phoenix.LiveView.AsyncResult

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    with {:ok, contract} <- Contracts.fetch_contract(socket.assigns.current_scope, id),
         {:ok, versions} <- Contracts.list_version_options(socket.assigns.current_scope, id) do
      {:ok,
       socket
       |> assign(:page_title, "Comparar · #{contract.name}")
       |> assign(:contract, contract)
       |> assign(:versions, versions)
       |> assign(:comparison, AsyncResult.ok(nil))
       |> assign(:mode, :unified)
       |> assign_compare_form(nil, nil)}
    else
      _ ->
        {:ok,
         socket
         |> put_flash(:error, "Contrato não encontrado.")
         |> push_navigate(to: ~p"/contracts")}
    end
  end

  @impl true
  def handle_params(params, _uri, socket) do
    from_id = params["from"]
    to_id = params["to"]
    socket = assign_compare_form(socket, from_id, to_id)

    if from_id && to_id do
      scope = socket.assigns.current_scope
      contract_id = socket.assigns.contract.id

      {:noreply,
       assign_async(
         socket,
         :comparison,
         fn -> compare_versions(scope, contract_id, from_id, to_id) end,
         reset: true
       )}
    else
      {:noreply, assign(socket, :comparison, AsyncResult.ok(nil))}
    end
  end

  @impl true
  def handle_event("compare", %{"compare" => %{"from" => from_id, "to" => to_id}}, socket) do
    {:noreply,
     push_patch(socket,
       to: ~p"/contracts/#{socket.assigns.contract.id}/compare?from=#{from_id}&to=#{to_id}"
     )}
  end

  def handle_event("mode", %{"value" => mode}, socket) do
    mode = if mode == "split", do: :split, else: :unified
    {:noreply, assign(socket, :mode, mode)}
  end

  defp assign_compare_form(socket, from_id, to_id) do
    versions = socket.assigns.versions
    newest = List.first(versions)
    previous = Enum.at(versions, 1)

    params = %{
      "from" => from_id || (previous && previous.id) || (newest && newest.id),
      "to" => to_id || (newest && newest.id)
    }

    assign(socket, :form, to_form(params, as: :compare))
  end

  defp compare_versions(scope, contract_id, from_id, to_id) do
    case Contracts.compare_versions(scope, contract_id, from_id, to_id) do
      {:ok, comparison} -> {:ok, %{comparison: comparison}}
      {:error, reason} -> {:error, reason}
    end
  end

  @impl true
  def render(assigns) do
    options =
      Enum.map(
        assigns.versions,
        &{"v#{&1.version_number} · #{short_hash(&1.version_hash)}", &1.id}
      )

    assigns = assign(assigns, :options, options)

    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <section id="contract-compare" class="space-y-7">
        <div>
          <.link
            navigate={~p"/contracts/#{@contract.id}"}
            class="mb-5 inline-flex items-center gap-2 text-xs font-bold text-slate-500 hover:text-slate-950"
          >
            <.icon name="hero-arrow-left" class="size-4" /> Voltar ao contrato
          </.link>
          <p class="text-xs font-bold uppercase tracking-[0.2em] text-cyan-700">
            Revisão de alterações
          </p>
          <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">Comparar versões</h1>
          <p class="mt-2 text-sm text-slate-500">{@contract.name}</p>
        </div>

        <.form
          for={@form}
          id="compare-form"
          phx-submit="compare"
          class="grid gap-4 rounded-2xl border border-slate-200 bg-white p-5 shadow-sm md:grid-cols-[1fr_auto_1fr_auto] md:items-end"
        >
          <.input
            field={@form[:from]}
            type="select"
            label="Versão de origem"
            options={@options}
            class="w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-sm"
          />
          <div class="hidden pb-3 text-slate-300 md:block">
            <.icon name="hero-arrow-right" class="size-5" />
          </div>
          <.input
            field={@form[:to]}
            type="select"
            label="Versão de destino"
            options={@options}
            class="w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-sm"
          />
          <button
            id="compare-button"
            type="submit"
            class="rounded-xl bg-slate-950 px-5 py-3 text-sm font-bold text-white hover:bg-cyan-800"
          >
            Comparar
          </button>
        </.form>

        <.async_result :let={comparison} assign={@comparison}>
          <:loading>
            <div
              id="comparison-loading"
              class="rounded-3xl border border-cyan-100 bg-white px-6 py-16 text-center shadow-sm"
            >
              <span class="mx-auto grid size-14 animate-pulse place-items-center rounded-2xl bg-cyan-50 text-cyan-700">
                <.icon name="hero-arrow-path" class="size-7 animate-spin" />
              </span>
              <h2 class="mt-4 font-bold text-slate-900">Comparando versões</h2>
              <p class="mt-1 text-sm text-slate-500">
                Documentos grandes são processados em segundo plano.
              </p>
            </div>
          </:loading>
          <:failed :let={_reason}>
            <div id="comparison-error" class="rounded-2xl border border-rose-200 bg-rose-50 p-5">
              <p class="font-bold text-rose-900">Não foi possível comparar essas versões.</p>
            </div>
          </:failed>
          <.comparison_results :if={comparison} comparison={comparison} mode={@mode} />
          <.comparison_empty :if={!comparison} />
        </.async_result>
      </section>
    </Layouts.app>
    """
  end

  attr :comparison, :map, required: true
  attr :mode, :atom, required: true

  defp comparison_results(assigns) do
    ~H"""
    <div id="comparison-results" class="space-y-5">
      <div class="grid gap-4 rounded-2xl border border-slate-200 bg-white p-5 md:grid-cols-[1fr_auto_1fr]">
        <.version_card version={@comparison.old_version} label="Origem" />
        <div class="hidden self-center text-slate-300 md:block">
          <.icon name="hero-arrow-right" class="size-6" />
        </div>
        <.version_card version={@comparison.new_version} label="Destino" />
      </div>
      <div class="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
        <div class="flex gap-2 text-xs font-bold">
          <span class="rounded-full bg-emerald-100 px-3 py-1.5 text-emerald-800">
            +{@comparison.diff.summary.added} blocos
          </span>
          <span class="rounded-full bg-rose-100 px-3 py-1.5 text-rose-800">
            −{@comparison.diff.summary.removed} blocos
          </span>
        </div>
        <div class="inline-flex rounded-xl border border-slate-200 bg-white p-1">
          <button
            id="unified-mode-button"
            type="button"
            phx-click="mode"
            value="unified"
            class={[
              "rounded-lg px-3 py-2 text-xs font-bold transition",
              @mode == :unified && "bg-slate-900 text-white",
              @mode != :unified && "text-slate-500"
            ]}
          >
            Unificado
          </button>
          <button
            id="split-mode-button"
            type="button"
            phx-click="mode"
            value="split"
            class={[
              "rounded-lg px-3 py-2 text-xs font-bold transition",
              @mode == :split && "bg-slate-900 text-white",
              @mode != :split && "text-slate-500"
            ]}
          >
            Lado a lado
          </button>
        </div>
      </div>
      <.contract_diff diff={@comparison.diff} mode={@mode} />
    </div>
    """
  end

  defp comparison_empty(assigns) do
    ~H"""
    <div
      id="comparison-empty"
      class="rounded-3xl border border-dashed border-slate-300 bg-white/60 px-6 py-16 text-center"
    >
      <span class="mx-auto grid size-14 place-items-center rounded-2xl bg-slate-100 text-slate-400">
        <.icon name="hero-arrows-right-left" class="size-7" />
      </span>
      <h2 class="mt-4 font-bold text-slate-900">Escolha duas versões</h2>
      <p class="mt-1 text-sm text-slate-500">
        O diff será calculado somente quando você solicitar.
      </p>
    </div>
    """
  end

  attr :version, :map, required: true
  attr :label, :string, required: true

  defp version_card(assigns) do
    ~H"""
    <div class="min-w-0">
      <p class="text-[10px] font-bold uppercase tracking-wider text-slate-400">{@label}</p>
      <p class="mt-1 text-lg font-bold text-slate-950">
        v{@version.version_number}
        <span class="font-mono text-sm text-cyan-700">{short_hash(@version.version_hash)}</span>
      </p>
      <p class="mt-2 truncate text-xs text-slate-500">
        {@version.author.email} · {format_datetime(@version.inserted_at)}
      </p>
    </div>
    """
  end
end

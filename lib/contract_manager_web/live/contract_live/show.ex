defmodule ContractManagerWeb.ContractLive.Show do
  use ContractManagerWeb, :live_view

  alias ContractManager.Contracts

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    case Contracts.fetch_contract(socket.assigns.current_scope, id) do
      {:ok, contract} ->
        {:ok,
         socket
         |> assign(:page_title, contract.name)
         |> assign(:contract, contract)
         |> assign(:can_edit?, Contracts.allowed?(socket.assigns.current_scope, :edit))
         |> assign(
           :can_change_status?,
           Contracts.allowed?(socket.assigns.current_scope, :change_status)
         )
         |> assign(
           :status_form,
           to_form(%{"status" => to_string(contract.status)}, as: :contract)
         )}

      _ ->
        {:ok,
         socket
         |> put_flash(:error, "Contrato não encontrado.")
         |> push_navigate(to: ~p"/contracts")}
    end
  end

  @impl true
  def handle_event("change-status", %{"contract" => %{"status" => status}}, socket) do
    case Contracts.change_status(socket.assigns.current_scope, socket.assigns.contract.id, status) do
      {:ok, contract} ->
        contract = %{contract | current_version: socket.assigns.contract.current_version}

        {:noreply,
         socket |> assign(:contract, contract) |> put_flash(:info, "Status atualizado.")}

      _ ->
        {:noreply, put_flash(socket, :error, "Não foi possível atualizar o status.")}
    end
  end

  @impl true
  def render(assigns) do
    version = assigns.contract.current_version
    assigns = assign(assigns, :version, version)

    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <section id="contract-show" class="space-y-7">
        <div class="flex flex-col gap-5 lg:flex-row lg:items-end lg:justify-between">
          <div class="min-w-0">
            <.link
              navigate={~p"/contracts"}
              class="mb-5 inline-flex items-center gap-2 text-xs font-bold text-slate-500 transition hover:text-slate-950"
            >
              <.icon name="hero-arrow-left" class="size-4" /> Todos os contratos
            </.link>
            <div class="flex flex-wrap items-center gap-2">
              <span class="rounded-full bg-cyan-100 px-2.5 py-1 text-[10px] font-bold uppercase tracking-wider text-cyan-800">
                {status_label(@contract.status)}
              </span>
              <span class="font-mono text-xs font-semibold text-slate-400">
                v{@version.version_number} · {short_hash(@version.version_hash)}
              </span>
            </div>
            <h1 class="mt-3 text-3xl font-bold tracking-tight text-slate-950 sm:text-4xl">
              {@contract.name}
            </h1>
          </div>
          <div class="flex flex-wrap gap-2">
            <.link
              id="download-current-docx"
              href={~p"/contracts/#{@contract.id}/versions/#{@version.id}/document"}
              class="inline-flex items-center gap-2 rounded-xl border border-slate-200 bg-white px-4 py-2.5 text-sm font-bold text-slate-700 transition hover:border-cyan-300 hover:text-cyan-800"
            >
              <.icon name="hero-arrow-down-tray" class="size-4" /> Baixar DOCX
            </.link>
            <.form
              :if={@can_change_status?}
              for={@status_form}
              id="contract-status-form"
              phx-change="change-status"
            >
              <.input
                field={@status_form[:status]}
                type="select"
                options={[{"Rascunho", "draft"}, {"Ativo", "active"}, {"Arquivado", "archived"}]}
                class="rounded-xl border border-slate-200 bg-white px-3 py-2.5 text-sm font-bold text-slate-700"
              />
            </.form>
            <.link
              :if={@can_edit?}
              id="edit-contract-button"
              navigate={~p"/contracts/#{@contract.id}/edit"}
              class="inline-flex items-center gap-2 rounded-xl bg-slate-950 px-4 py-2.5 text-sm font-bold text-white transition hover:bg-cyan-800"
            >
              <.icon name="hero-pencil-square" class="size-4" /> Editar
            </.link>
            <.link
              id="contract-history-button"
              navigate={~p"/contracts/#{@contract.id}/history"}
              class="inline-flex items-center gap-2 rounded-xl border border-slate-200 bg-white px-4 py-2.5 text-sm font-bold text-slate-700 transition hover:border-slate-300"
            >
              <.icon name="hero-clock" class="size-4" /> Histórico
            </.link>
            <.link
              id="contract-compare-button"
              navigate={~p"/contracts/#{@contract.id}/compare"}
              class="inline-flex items-center gap-2 rounded-xl border border-slate-200 bg-white px-4 py-2.5 text-sm font-bold text-slate-700 transition hover:border-slate-300"
            >
              <.icon name="hero-arrows-right-left" class="size-4" /> Comparar
            </.link>
          </div>
        </div>

        <div
          id="current-version-metadata"
          class="grid gap-px overflow-hidden rounded-2xl border border-slate-200 bg-slate-200 sm:grid-cols-2 lg:grid-cols-4"
        >
          <.metadata label="Autor" value={@version.author.email} icon="hero-user" />
          <.metadata
            label="Criada em"
            value={format_datetime(@version.inserted_at)}
            icon="hero-calendar-days"
          />
          <.metadata
            label="Commit"
            value={@version.version_hash}
            short={true}
            icon="hero-finger-print"
          />
          <.metadata
            label="Parent"
            value={@version.parent_version && @version.parent_version.version_hash}
            short={true}
            icon="hero-link"
          />
        </div>

        <div
          id="current-version-message"
          class="rounded-2xl border border-slate-200 bg-white px-6 py-4 shadow-sm sm:px-10"
        >
          <div>
            <p class="text-xs font-bold uppercase tracking-wider text-slate-400">
              Mensagem da versão
            </p>
            <p class="mt-1 text-sm font-semibold text-slate-700">
              {@version.message || "Alteração sem mensagem"}
            </p>
          </div>
        </div>
      </section>
    </Layouts.app>
    """
  end

  attr :label, :string, required: true
  attr :value, :any, default: nil
  attr :icon, :string, required: true
  attr :short, :boolean, default: false

  defp metadata(assigns) do
    ~H"""
    <div class="bg-white p-4">
      <div class="flex items-start gap-3">
        <span class="grid size-8 shrink-0 place-items-center rounded-lg bg-slate-100 text-slate-500">
          <.icon name={@icon} class="size-4" />
        </span>
        <div class="min-w-0">
          <p class="text-[10px] font-bold uppercase tracking-wider text-slate-400">{@label}</p>
          <p class={["mt-1 truncate text-xs font-semibold text-slate-700", @short && "font-mono"]}>
            {if(@short, do: short_hash(@value), else: @value || "—")}
          </p>
        </div>
      </div>
    </div>
    """
  end
end

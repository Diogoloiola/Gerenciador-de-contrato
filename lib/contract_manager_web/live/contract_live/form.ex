defmodule ContractManagerWeb.ContractLive.Form do
  use ContractManagerWeb, :live_view

  alias ContractManager.Contracts
  alias ContractManager.Contracts.{ContractForm, Document}

  @impl true
  def mount(params, _session, socket) do
    permission = if socket.assigns.live_action == :new, do: :create, else: :edit

    if Contracts.allowed?(socket.assigns.current_scope, permission) do
      {:ok, apply_action(socket, socket.assigns.live_action, params)}
    else
      {:ok,
       socket
       |> put_flash(:error, "Você não possui permissão para editar contratos.")
       |> push_navigate(to: ~p"/contracts")}
    end
  end

  defp apply_action(socket, :new, _params) do
    form = %ContractForm{content: Jason.encode!(Document.empty())}

    socket
    |> assign(:page_title, "Novo contrato")
    |> assign(:contract, nil)
    |> assign(:conflict, nil)
    |> assign(:form, to_form(ContractForm.create_changeset(form)))
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    case Contracts.fetch_contract(socket.assigns.current_scope, id) do
      {:ok, contract} ->
        version = contract.current_version

        form = %ContractForm{
          content: Jason.encode!(version.content),
          base_version_id: version.id
        }

        socket
        |> assign(:page_title, "Editar #{contract.name}")
        |> assign(:contract, contract)
        |> assign(:conflict, nil)
        |> assign(:form, to_form(ContractForm.edit_changeset(form)))

      _ ->
        socket
        |> put_flash(:error, "Contrato não encontrado.")
        |> push_navigate(to: ~p"/contracts")
    end
  end

  @impl true
  def handle_event("validate", %{"contract_form" => params}, socket) do
    changeset =
      changeset_for_action(socket.assigns.live_action, socket.assigns.form.source.data, params)

    {:noreply, assign(socket, :form, to_form(changeset, action: :validate))}
  end

  def handle_event(
        "save",
        %{"contract_form" => params},
        %{assigns: %{live_action: :new}} = socket
      ) do
    changeset = ContractForm.create_changeset(socket.assigns.form.source.data, params)

    if changeset.valid? do
      save_new_contract(socket, params)
    else
      {:noreply, assign(socket, :form, to_form(changeset, action: :insert))}
    end
  end

  def handle_event("save", %{"contract_form" => params}, socket) do
    changeset = ContractForm.edit_changeset(socket.assigns.form.source.data, params)

    if changeset.valid? do
      save_contract_version(socket, params)
    else
      {:noreply, assign(socket, :form, to_form(changeset, action: :insert))}
    end
  end

  defp save_new_contract(socket, params) do
    case Contracts.create_contract(socket.assigns.current_scope, params) do
      {:ok, contract} ->
        {:noreply,
         socket
         |> put_flash(:info, "Contrato criado com a versão inicial.")
         |> push_navigate(to: ~p"/contracts/#{contract.id}")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, error_message(reason))}
    end
  end

  defp save_contract_version(socket, params) do
    case Contracts.create_version(
           socket.assigns.current_scope,
           socket.assigns.contract.id,
           params
         ) do
      {:ok, version} ->
        {:noreply,
         socket
         |> put_flash(:info, "Versão v#{version.version_number} criada com sucesso.")
         |> push_navigate(to: ~p"/contracts/#{socket.assigns.contract.id}")}

      {:error, {:conflict, conflict}} ->
        {:noreply, assign(socket, :conflict, conflict)}

      {:error, :unchanged} ->
        {:noreply, put_flash(socket, :info, "O conteúdo não possui alterações reais.")}

      {:error, reason} ->
        {:noreply, put_flash(socket, :error, error_message(reason))}
    end
  end

  defp changeset_for_action(:new, data, params), do: ContractForm.create_changeset(data, params)
  defp changeset_for_action(:edit, data, params), do: ContractForm.edit_changeset(data, params)

  defp error_message(:document_too_large), do: "O documento excede o limite permitido."
  defp error_message(:unsafe_link), do: "O documento contém um link não permitido."
  defp error_message(:unauthorized), do: "Você não possui permissão para esta operação."

  defp error_message(_),
    do: "Não foi possível salvar o contrato. Revise os dados e tente novamente."

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope}>
      <section id="contract-form-page" class="mx-auto max-w-5xl space-y-7">
        <div>
          <.link
            navigate={if(@contract, do: ~p"/contracts/#{@contract.id}", else: ~p"/contracts")}
            class="mb-5 inline-flex items-center gap-2 text-xs font-bold text-slate-500 transition hover:text-slate-950"
          >
            <.icon name="hero-arrow-left" class="size-4" /> Voltar
          </.link>
          <p class="text-xs font-bold uppercase tracking-[0.2em] text-cyan-700">
            {if(@contract, do: "Novo snapshot", else: "Novo repositório")}
          </p>
          <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">{@page_title}</h1>
          <p :if={@contract} class="mt-2 text-sm text-slate-500">
            Base atual: v{@contract.current_version.version_number} · {short_hash(
              @contract.current_version.version_hash
            )}
          </p>
        </div>

        <div
          :if={@conflict}
          id="edit-conflict"
          class="rounded-2xl border border-amber-300 bg-amber-50 p-5 text-amber-950"
        >
          <div class="flex gap-3">
            <.icon name="hero-exclamation-triangle" class="mt-0.5 size-5 shrink-0" />
            <div>
              <p class="font-bold">Este contrato mudou enquanto você editava.</p>
              <p class="mt-1 text-sm">
                A versão atual é v{@conflict.version_number}. Seu conteúdo permanece no editor; abra a versão atual antes de tentar novamente.
              </p>
            </div>
          </div>
        </div>

        <.form
          for={@form}
          id="contract-form"
          phx-change="validate"
          phx-submit="save"
          class="space-y-6"
        >
          <.input
            :if={@live_action == :new}
            field={@form[:name]}
            type="text"
            label="Nome do contrato"
            placeholder="Ex.: Contrato de Prestação de Serviços"
            class="w-full rounded-xl border border-slate-300 bg-white px-4 py-3 text-sm shadow-sm outline-none transition focus:border-cyan-600 focus:ring-4 focus:ring-cyan-100"
          />
          <.input :if={@live_action == :edit} field={@form[:base_version_id]} type="hidden" />

          <div>
            <label class="mb-2 block text-sm font-bold text-slate-800">Conteúdo</label>
            <.contract_editor id="contract-rich-editor" field={@form[:content]} />
          </div>

          <.input
            field={@form[:message]}
            type="text"
            label="Mensagem da alteração"
            placeholder={
              if(@contract, do: "Ex.: Atualização da cláusula de pagamento", else: "Versão inicial")
            }
            class="w-full rounded-xl border border-slate-300 bg-white px-4 py-3 text-sm shadow-sm outline-none transition focus:border-cyan-600 focus:ring-4 focus:ring-cyan-100"
          />

          <div class="flex flex-col-reverse gap-3 border-t border-slate-200 pt-6 sm:flex-row sm:justify-end">
            <.link
              navigate={if(@contract, do: ~p"/contracts/#{@contract.id}", else: ~p"/contracts")}
              class="rounded-xl px-5 py-3 text-center text-sm font-bold text-slate-600 transition hover:bg-slate-100"
            >
              Cancelar
            </.link>
            <button
              id="save-contract-button"
              type="submit"
              phx-disable-with="Salvando…"
              class="inline-flex items-center justify-center gap-2 rounded-xl bg-slate-950 px-6 py-3 text-sm font-bold text-white shadow-lg transition hover:-translate-y-0.5 hover:bg-cyan-800 disabled:opacity-60"
            >
              <.icon name="hero-cloud-arrow-up" class="size-4" /> {if(@contract,
                do: "Salvar nova versão",
                else: "Criar contrato"
              )}
            </button>
          </div>
        </.form>
      </section>
    </Layouts.app>
    """
  end
end

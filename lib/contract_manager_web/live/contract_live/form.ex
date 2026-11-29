defmodule ContractManagerWeb.ContractLive.Form do
  use ContractManagerWeb, :live_view

  alias ContractManager.Contracts
  alias ContractManager.Contracts.ContractForm

  @impl true
  def mount(params, _session, socket) do
    permission = if socket.assigns.live_action == :new, do: :create, else: :edit

    if Contracts.allowed?(socket.assigns.current_scope, permission) do
      socket =
        socket
        |> apply_action(socket.assigns.live_action, params)
        |> assign(:conflict, nil)
        |> assign(:loading, true)
        |> assign(:saving, false)
        |> assign(:saving_ref, nil)
        |> assign(:dirty, false)
        |> assign(:resetting, false)
        |> assign(:editor_error, nil)
        |> allow_docx_upload()

      {:ok, socket}
    else
      {:ok,
       socket
       |> put_flash(:error, "Você não possui permissão para editar contratos.")
       |> push_navigate(to: ~p"/contracts")}
    end
  end

  defp apply_action(socket, :new, _params) do
    socket
    |> assign(:page_title, "Novo contrato")
    |> assign(:contract, nil)
    |> assign(:version, nil)
    |> assign(:document_url, nil)
    |> assign(:form, to_form(ContractForm.create_changeset(%ContractForm{})))
  end

  defp apply_action(socket, :edit, %{"id" => id}) do
    case Contracts.fetch_contract(socket.assigns.current_scope, id) do
      {:ok, contract} ->
        version = contract.current_version

        socket
        |> assign(:page_title, "Editar #{contract.name}")
        |> assign(:contract, contract)
        |> assign(:version, version)
        |> assign(:document_url, document_url(contract.id, version.id))
        |> assign(
          :form,
          to_form(ContractForm.edit_changeset(%ContractForm{base_version_id: version.id}))
        )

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

  def handle_event("docx_ready", _params, socket) do
    {:noreply,
     socket
     |> assign(:loading, false)
     |> assign(:editor_error, nil)
     |> maybe_finish_reset()}
  end

  def handle_event("docx_dirty", _params, socket), do: {:noreply, assign(socket, :dirty, true)}

  def handle_event("docx_load_error", %{"reason" => reason}, socket) do
    {:noreply,
     socket
     |> assign(:loading, false)
     |> assign(:editor_error, reason)
     |> put_flash(:error, "Falha ao carregar o DOCX.")}
  end

  def handle_event("docx_save_error", %{"reason" => reason}, socket) do
    {:noreply,
     socket
     |> assign(:saving, false)
     |> assign(:saving_ref, nil)
     |> put_flash(:error, "Falha ao salvar: #{reason}")}
  end

  def handle_event("request_save", _params, socket), do: request_save(socket)
  def handle_event("docx_save_requested", _params, socket), do: request_save(socket)

  def handle_event("cancel_edits", _params, socket) do
    if socket.assigns.dirty and not socket.assigns.saving do
      {:noreply,
       socket
       |> assign(:resetting, true)
       |> assign(:loading, true)
       |> push_event("docx:reload", %{url: socket.assigns.document_url})}
    else
      {:noreply, socket}
    end
  end

  defp request_save(socket) do
    changeset = validate_current_form(socket)

    cond do
      socket.assigns.saving ->
        {:noreply, socket}

      socket.assigns.loading ->
        {:noreply, put_flash(socket, :error, "Aguarde o carregamento do documento.")}

      not changeset.valid? ->
        {:noreply, assign(socket, :form, to_form(changeset, action: :validate))}

      true ->
        saving_ref = make_ref()
        Process.send_after(self(), {:docx_save_timeout, saving_ref}, 60_000)

        {:noreply,
         socket
         |> assign(:saving, true)
         |> assign(:saving_ref, saving_ref)
         |> push_event("docx:request-save", %{})}
    end
  end

  @impl true
  def handle_info({:docx_save_timeout, saving_ref}, socket) do
    if socket.assigns.saving_ref == saving_ref do
      {:noreply,
       socket
       |> assign(:saving, false)
       |> assign(:saving_ref, nil)
       |> put_flash(:error, "O salvamento demorou mais que o esperado. Tente novamente.")}
    else
      {:noreply, socket}
    end
  end

  defp handle_docx_upload_progress(:docx, entry, socket) do
    cond do
      entry.done? and socket.assigns.saving ->
        persist_uploaded_entry(socket, entry)

      entry.done? ->
        consume_uploaded_entry(socket, entry, fn _meta -> {:ok, :ignored} end)
        {:noreply, socket}

      true ->
        {:noreply, socket}
    end
  end

  defp persist_uploaded_entry(socket, entry) do
    changeset = validate_current_form(socket)

    cond do
      not changeset.valid? ->
        {:noreply,
         socket
         |> assign(:saving, false)
         |> assign(:saving_ref, nil)
         |> assign(:form, to_form(changeset, action: :validate))}

      true ->
        case read_uploaded_entry(socket, entry) do
          {bytes, filename} -> persist_document(socket, changeset, bytes, filename)
          _error -> {:noreply, save_error(socket, "Não foi possível ler o DOCX enviado.")}
        end
    end
  end

  defp persist_document(%{assigns: %{live_action: :new}} = socket, changeset, bytes, filename) do
    attrs = %{
      name: Ecto.Changeset.get_field(changeset, :name),
      message: Ecto.Changeset.get_field(changeset, :message),
      content: bytes,
      metadata: %{"filename" => Path.basename(filename)}
    }

    case Contracts.create_contract(socket.assigns.current_scope, attrs) do
      {:ok, contract} ->
        {:noreply,
         socket
         |> push_event("docx:saved", %{})
         |> put_flash(:info, "Contrato criado com a versão inicial.")
         |> push_navigate(to: ~p"/contracts/#{contract.id}")}

      {:error, reason} ->
        {:noreply, save_error(socket, error_message(reason))}
    end
  end

  defp persist_document(socket, changeset, bytes, filename) do
    attrs = %{
      base_version_id: Ecto.Changeset.get_field(changeset, :base_version_id),
      message: Ecto.Changeset.get_field(changeset, :message),
      content: bytes,
      metadata: %{"filename" => Path.basename(filename)}
    }

    case Contracts.create_version(
           socket.assigns.current_scope,
           socket.assigns.contract.id,
           attrs
         ) do
      {:ok, version} ->
        {:noreply,
         socket
         |> push_event("docx:saved", %{})
         |> put_flash(:info, "Versão v#{version.version_number} criada com sucesso.")
         |> push_navigate(to: ~p"/contracts/#{socket.assigns.contract.id}")}

      {:error, {:conflict, conflict}} ->
        {:noreply,
         socket
         |> assign(:saving, false)
         |> assign(:saving_ref, nil)
         |> assign(:conflict, conflict)}

      {:error, :unchanged} ->
        {:noreply,
         socket
         |> assign(:saving, false)
         |> assign(:saving_ref, nil)
         |> put_flash(:info, "O documento não possui alterações reais.")}

      {:error, reason} ->
        {:noreply, save_error(socket, error_message(reason))}
    end
  end

  defp validate_current_form(socket) do
    changeset_for_action(
      socket.assigns.live_action,
      socket.assigns.form.source.data,
      socket.assigns.form.params || %{}
    )
  end

  defp changeset_for_action(:new, data, params), do: ContractForm.create_changeset(data, params)
  defp changeset_for_action(:edit, data, params), do: ContractForm.edit_changeset(data, params)

  defp read_uploaded_entry(socket, entry) do
    consume_uploaded_entry(socket, entry, fn %{path: path} ->
      case File.read(path) do
        {:ok, bytes} -> {:ok, {bytes, entry.client_name}}
        {:error, reason} -> {:ok, {:error, reason}}
      end
    end)
  end

  defp allow_docx_upload(socket) do
    allow_upload(socket, :docx,
      accept: ~w(.docx),
      auto_upload: true,
      progress: &handle_docx_upload_progress/3,
      max_entries: 1,
      max_file_size: 15_000_000
    )
  end

  defp maybe_finish_reset(%{assigns: %{resetting: true}} = socket) do
    socket
    |> assign(:dirty, false)
    |> assign(:resetting, false)
  end

  defp maybe_finish_reset(socket), do: socket

  defp save_error(socket, message) do
    socket
    |> assign(:saving, false)
    |> assign(:saving_ref, nil)
    |> put_flash(:error, message)
  end

  defp error_message(:document_too_large), do: "O documento excede o limite permitido."
  defp error_message(:invalid_docx), do: "O arquivo gerado não é um DOCX válido."
  defp error_message(:unauthorized), do: "Você não possui permissão para esta operação."
  defp error_message(_reason), do: "Não foi possível salvar o contrato."

  defp document_url(contract_id, version_id) do
    ~p"/contracts/#{contract_id}/versions/#{version_id}/document"
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} current_scope={@current_scope} container_class="max-w-[1600px]">
      <section id="contract-form-page" class="space-y-5">
        <header class="flex flex-col gap-4 lg:flex-row lg:items-end lg:justify-between">
          <div>
            <.link
              navigate={if(@contract, do: ~p"/contracts/#{@contract.id}", else: ~p"/contracts")}
              class="mb-4 inline-flex items-center gap-2 text-xs font-bold text-slate-500 transition hover:text-slate-950"
            >
              <.icon name="hero-arrow-left" class="size-4" /> Voltar
            </.link>
            <p class="text-xs font-bold uppercase tracking-[0.2em] text-cyan-700">
              {if(@contract, do: "Novo snapshot DOCX", else: "Novo contrato DOCX")}
            </p>
            <h1 class="mt-2 text-3xl font-bold tracking-tight text-slate-950">{@page_title}</h1>
            <p :if={@version} class="mt-2 text-sm text-slate-500">
              Base atual: v{@version.version_number} · {short_hash(@version.version_hash)}
            </p>
          </div>

          <div class="flex flex-wrap gap-2">
            <button
              id="cancel-docx-edits"
              type="button"
              phx-click="cancel_edits"
              disabled={!@dirty or @saving}
              class="rounded-xl border border-slate-200 bg-white px-4 py-2.5 text-sm font-bold text-slate-700 transition hover:border-slate-300 disabled:cursor-not-allowed disabled:opacity-40"
            >
              Descartar alterações
            </button>
            <button
              id="save-contract-button"
              type="button"
              phx-click="request_save"
              disabled={@saving or @loading}
              class="inline-flex items-center gap-2 rounded-xl bg-slate-950 px-5 py-2.5 text-sm font-bold text-white shadow-lg transition hover:-translate-y-0.5 hover:bg-cyan-800 disabled:cursor-not-allowed disabled:opacity-50"
            >
              <%= if @saving do %>
                <span class="size-4 animate-spin rounded-full border-2 border-current border-t-transparent">
                </span>
                Salvando…
              <% else %>
                <.icon name="hero-cloud-arrow-up" class="size-4" />
                {if(@contract, do: "Salvar nova versão", else: "Criar contrato")}
              <% end %>
            </button>
          </div>
        </header>

        <div
          :if={@conflict}
          id="edit-conflict"
          class="rounded-2xl border border-amber-300 bg-amber-50 p-4 text-sm text-amber-950"
        >
          A versão atual é v{@conflict.version_number}. Seu documento permanece no editor; recarregue a versão atual antes de salvar novamente.
        </div>

        <div
          :if={@editor_error}
          id="docx-editor-error"
          class="rounded-2xl border border-rose-200 bg-rose-50 p-4 text-sm text-rose-900"
        >
          Não foi possível carregar o documento: {@editor_error}
        </div>

        <.form
          for={@form}
          id="contract-metadata-form"
          phx-change="validate"
          class="grid gap-4 rounded-2xl border border-slate-200 bg-white p-4 shadow-sm md:grid-cols-2"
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
          <.input
            field={@form[:message]}
            type="text"
            label="Mensagem da alteração"
            placeholder={
              if(@contract, do: "Ex.: Atualização da cláusula de pagamento", else: "Versão inicial")
            }
            class="w-full rounded-xl border border-slate-300 bg-white px-4 py-3 text-sm shadow-sm outline-none transition focus:border-cyan-600 focus:ring-4 focus:ring-cyan-100"
          />
          <.live_file_input upload={@uploads.docx} class="hidden" />
        </.form>

        <div
          id="docx-editor"
          phx-hook="DocxEditorHook"
          data-document-url={@document_url}
          data-version-id={@version && @version.id}
          data-pdf-url={@contract && ~p"/contracts/#{@contract.id}/pdf"}
          data-title={(@contract && @contract.name) || "Novo contrato"}
          data-author={@current_scope.user.email}
          class="relative h-[72vh] min-h-[560px] overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-xl shadow-slate-900/5"
        >
          <div
            id="docx-editor-vanilla"
            data-docx-editor-mount
            phx-update="ignore"
            class="h-full w-full"
          >
          </div>

          <div
            :if={@loading}
            id="docx-editor-loading"
            class="absolute inset-0 z-50 flex flex-col items-center justify-center gap-3 bg-white/90 backdrop-blur-sm"
          >
            <span class="size-9 animate-spin rounded-full border-4 border-cyan-100 border-t-cyan-700">
            </span>
            <p class="text-sm font-bold text-slate-600">Preparando editor DOCX…</p>
          </div>
        </div>
      </section>
    </Layouts.app>
    """
  end
end

defmodule ContractManagerWeb.ContractComponents do
  use Phoenix.Component

  import ContractManagerWeb.CoreComponents

  attr :diff, :map, required: true
  attr :mode, :atom, values: [:unified, :split], default: :unified

  def contract_diff(assigns) do
    assigns =
      assigns
      |> assign(:id, if(assigns.mode == :unified, do: "unified-diff", else: "split-diff"))
      |> assign(:old_text, Base.encode64(assigns.diff.old_text))
      |> assign(:new_text, Base.encode64(assigns.diff.new_text))

    ~H"""
    <div
      id={@id}
      phx-hook="ContractDiff"
      phx-update="ignore"
      data-mode={@mode}
      data-old-text={@old_text}
      data-new-text={@new_text}
      class="contract-diff-viewer"
    >
      <div class="flex items-center justify-center gap-2 px-5 py-12 text-sm text-slate-400">
        <.icon name="hero-arrow-path" class="size-4 animate-spin" /> Preparando comparação…
      </div>
    </div>
    """
  end

  def short_hash(hash) when is_binary(hash), do: String.slice(hash, 0, 7)
  def short_hash(_hash), do: "—"

  def format_datetime(%DateTime{} = datetime),
    do: Calendar.strftime(datetime, "%d/%m/%Y às %H:%M")

  def format_datetime(_datetime), do: "—"

  def status_label(:draft), do: "Rascunho"
  def status_label(:active), do: "Ativo"
  def status_label(:archived), do: "Arquivado"
  def status_label(status), do: to_string(status)
end

defmodule ContractManagerWeb.ContractComponents do
  use Phoenix.Component

  import ContractManagerWeb.CoreComponents

  attr :content, :map, required: true
  attr :class, :any, default: nil

  def document(assigns) do
    ~H"""
    <article class={["contract-document", @class]}>
      <.document_node :for={node <- Map.get(@content, "content", [])} node={node} />
    </article>
    """
  end

  attr :node, :map, required: true

  def document_node(%{node: %{"type" => "paragraph"}} = assigns) do
    ~H"""
    <p class={alignment_class(@node)}>
      <.document_node :for={child <- Map.get(@node, "content", [])} node={child} />
    </p>
    """
  end

  def document_node(%{node: %{"type" => "heading"}} = assigns) do
    ~H"""
    <%= case get_in(@node, ["attrs", "level"]) do %>
      <% 1 -> %>
        <h1 class={alignment_class(@node)}>
          <.document_node :for={child <- Map.get(@node, "content", [])} node={child} />
        </h1>
      <% 2 -> %>
        <h2 class={alignment_class(@node)}>
          <.document_node :for={child <- Map.get(@node, "content", [])} node={child} />
        </h2>
      <% _ -> %>
        <h3 class={alignment_class(@node)}>
          <.document_node :for={child <- Map.get(@node, "content", [])} node={child} />
        </h3>
    <% end %>
    """
  end

  def document_node(%{node: %{"type" => "text"}} = assigns) do
    assigns = assign(assigns, :marks, Map.get(assigns.node, "marks", []))

    ~H"""
    <.marked_text text={@node["text"]} marks={@marks} />
    """
  end

  def document_node(%{node: %{"type" => "bulletList"}} = assigns) do
    ~H"""
    <ul><.document_node :for={child <- Map.get(@node, "content", [])} node={child} /></ul>
    """
  end

  def document_node(%{node: %{"type" => "orderedList"}} = assigns) do
    ~H"""
    <ol start={get_in(@node, ["attrs", "start"]) || 1}>
      <.document_node :for={child <- Map.get(@node, "content", [])} node={child} />
    </ol>
    """
  end

  def document_node(%{node: %{"type" => "listItem"}} = assigns) do
    ~H"""
    <li><.document_node :for={child <- Map.get(@node, "content", [])} node={child} /></li>
    """
  end

  def document_node(%{node: %{"type" => "blockquote"}} = assigns) do
    ~H"""
    <blockquote>
      <.document_node :for={child <- Map.get(@node, "content", [])} node={child} />
    </blockquote>
    """
  end

  def document_node(%{node: %{"type" => "codeBlock"}} = assigns) do
    ~H"""
    <pre><code><.document_node :for={child <- Map.get(@node, "content", [])} node={child} /></code></pre>
    """
  end

  def document_node(%{node: %{"type" => "hardBreak"}} = assigns), do: ~H"<br />"
  def document_node(%{node: %{"type" => "horizontalRule"}} = assigns), do: ~H"<hr />"

  def document_node(%{node: %{"type" => "table"}} = assigns) do
    ~H"""
    <div class="overflow-x-auto">
      <table>
        <tbody>
          <.document_node :for={child <- Map.get(@node, "content", [])} node={child} />
        </tbody>
      </table>
    </div>
    """
  end

  def document_node(%{node: %{"type" => "tableRow"}} = assigns) do
    ~H"""
    <tr><.document_node :for={child <- Map.get(@node, "content", [])} node={child} /></tr>
    """
  end

  def document_node(%{node: %{"type" => "tableCell"}} = assigns) do
    ~H"""
    <td colspan={get_in(@node, ["attrs", "colspan"])} rowspan={get_in(@node, ["attrs", "rowspan"])}>
      <.document_node :for={child <- Map.get(@node, "content", [])} node={child} />
    </td>
    """
  end

  def document_node(%{node: %{"type" => "tableHeader"}} = assigns) do
    ~H"""
    <th colspan={get_in(@node, ["attrs", "colspan"])} rowspan={get_in(@node, ["attrs", "rowspan"])}>
      <.document_node :for={child <- Map.get(@node, "content", [])} node={child} />
    </th>
    """
  end

  def document_node(assigns) do
    ~H"""
    <.document_node :for={child <- Map.get(@node, "content", [])} node={child} />
    """
  end

  attr :text, :string, required: true
  attr :marks, :list, default: []

  def marked_text(%{marks: []} = assigns), do: ~H"{@text}"

  def marked_text(assigns) do
    [mark | rest] = assigns.marks
    assigns = assign(assigns, mark: mark, rest: rest)

    ~H"""
    <%= case @mark["type"] do %>
      <% "bold" -> %>
        <strong><.marked_text text={@text} marks={@rest} /></strong>
      <% "italic" -> %>
        <em><.marked_text text={@text} marks={@rest} /></em>
      <% "underline" -> %>
        <u><.marked_text text={@text} marks={@rest} /></u>
      <% "strike" -> %>
        <s><.marked_text text={@text} marks={@rest} /></s>
      <% "code" -> %>
        <code><.marked_text text={@text} marks={@rest} /></code>
      <% "link" -> %>
        <a
          href={get_in(@mark, ["attrs", "href"])}
          target={get_in(@mark, ["attrs", "target"])}
          rel="noopener noreferrer nofollow"
        >
          <.marked_text text={@text} marks={@rest} />
        </a>
      <% _ -> %>
        <.marked_text text={@text} marks={@rest} />
    <% end %>
    """
  end

  attr :field, Phoenix.HTML.FormField, required: true
  attr :id, :string, required: true

  def contract_editor(assigns) do
    ~H"""
    <div
      id={@id}
      phx-hook="ContractEditor"
      phx-update="ignore"
      class="overflow-hidden rounded-2xl border border-slate-200 bg-white shadow-sm"
    >
      <.input field={@field} type="hidden" data-editor-input />
      <div
        class="flex flex-wrap items-center gap-1 border-b border-slate-200 bg-slate-50 p-2"
        role="toolbar"
        aria-label="Formatação do contrato"
      >
        <.editor_button id={"#{@id}-bold"} command="bold" icon="hero-bold" label="Negrito" />
        <.editor_button id={"#{@id}-italic"} command="italic" icon="hero-pencil" label="Itálico" />
        <.editor_button
          id={"#{@id}-underline"}
          command="underline"
          icon="hero-minus"
          label="Sublinhado"
        />
        <.editor_button id={"#{@id}-strike"} command="strike" icon="hero-backspace" label="Riscado" />
        <span class="mx-1 h-6 w-px bg-slate-200"></span>
        <.editor_button id={"#{@id}-h1"} command="heading-1" text="H1" label="Título principal" />
        <.editor_button id={"#{@id}-h2"} command="heading-2" text="H2" label="Subtítulo" />
        <.editor_button
          id={"#{@id}-bullet"}
          command="bullet-list"
          icon="hero-list-bullet"
          label="Lista"
        />
        <.editor_button id={"#{@id}-ordered"} command="ordered-list" text="1." label="Lista numerada" />
        <.editor_button
          id={"#{@id}-quote"}
          command="blockquote"
          icon="hero-chat-bubble-bottom-center-text"
          label="Citação"
        />
        <span class="mx-1 h-6 w-px bg-slate-200"></span>
        <.editor_button
          id={"#{@id}-left"}
          command="align-left"
          icon="hero-bars-3-bottom-left"
          label="Alinhar à esquerda"
        />
        <.editor_button
          id={"#{@id}-center"}
          command="align-center"
          icon="hero-bars-3"
          label="Centralizar"
        />
        <.editor_button
          id={"#{@id}-right"}
          command="align-right"
          icon="hero-bars-3-bottom-right"
          label="Alinhar à direita"
        />
        <.editor_button id={"#{@id}-link"} command="link" icon="hero-link" label="Link" />
        <.editor_button
          id={"#{@id}-table"}
          command="insert-table"
          icon="hero-table-cells"
          label="Inserir tabela"
        />
        <.editor_button
          id={"#{@id}-row"}
          command="add-row"
          icon="hero-bars-arrow-down"
          label="Adicionar linha"
        />
        <.editor_button
          id={"#{@id}-column"}
          command="add-column"
          icon="hero-bars-arrow-right"
          label="Adicionar coluna"
        />
        <.editor_button
          id={"#{@id}-undo"}
          command="undo"
          icon="hero-arrow-uturn-left"
          label="Desfazer"
        />
        <.editor_button
          id={"#{@id}-redo"}
          command="redo"
          icon="hero-arrow-uturn-right"
          label="Refazer"
        />
      </div>
      <div data-editor-surface class="px-7 py-6 sm:px-10"></div>
    </div>
    """
  end

  attr :id, :string, required: true
  attr :command, :string, required: true
  attr :label, :string, required: true
  attr :icon, :string, default: nil
  attr :text, :string, default: nil

  defp editor_button(assigns) do
    ~H"""
    <button
      id={@id}
      type="button"
      data-editor-command={@command}
      title={@label}
      aria-label={@label}
      class="inline-flex size-9 items-center justify-center rounded-lg text-sm font-semibold text-slate-600 transition hover:bg-white hover:text-slate-950 hover:shadow-sm"
    >
      <.icon :if={@icon} name={@icon} class="size-4" />
      <span :if={@text}>{@text}</span>
    </button>
    """
  end

  attr :diff, :map, required: true
  attr :mode, :atom, values: [:unified, :split], default: :unified

  def contract_diff(%{mode: :unified} = assigns) do
    ~H"""
    <div id="unified-diff" class="space-y-3">
      <div
        :for={{block, index} <- Enum.with_index(@diff.blocks)}
        id={"diff-block-#{index}"}
        class={diff_block_class(block.kind)}
      >
        <%= case block.kind do %>
          <% :equal -> %>
            <.document content={wrap_node(block.old)} />
          <% :deleted -> %>
            <div class="diff-prefix">−</div>
            <.document content={wrap_node(block.old)} />
          <% :inserted -> %>
            <div class="diff-prefix">+</div>
            <.document content={wrap_node(block.new)} />
          <% :changed -> %>
            <div class="grid gap-2">
              <div class="diff-inline diff-inline-old">
                <span class="diff-prefix">−</span> <.inline_diff script={block.inline} side={:old} />
              </div>
              <div class="diff-inline diff-inline-new">
                <span class="diff-prefix">+</span> <.inline_diff script={block.inline} side={:new} />
              </div>
            </div>
        <% end %>
      </div>
    </div>
    """
  end

  def contract_diff(assigns) do
    ~H"""
    <div id="split-diff" class="overflow-hidden rounded-2xl border border-slate-200">
      <div
        :for={{block, index} <- Enum.with_index(@diff.blocks)}
        id={"split-diff-block-#{index}"}
        class="grid md:grid-cols-2"
      >
        <div class={[
          "min-w-0 border-b border-slate-200 p-5 md:border-r",
          block.kind in [:deleted, :changed] && "bg-rose-50"
        ]}>
          <.document :if={block.old} content={wrap_node(block.old)} />
        </div>
        <div class={[
          "min-w-0 border-b border-slate-200 p-5",
          block.kind in [:inserted, :changed] && "bg-emerald-50"
        ]}>
          <.document :if={block.new} content={wrap_node(block.new)} />
        </div>
      </div>
    </div>
    """
  end

  attr :script, :list, required: true
  attr :side, :atom, required: true

  defp inline_diff(assigns) do
    ~H"""
    <span class="diff-content">
      <%= for {operation, tokens} <- @script do %>
        <span :if={show_operation?(operation, @side)} class={inline_diff_class(operation)}>
          <.diff_token :for={token <- tokens} token={token} />
        </span>
      <% end %>
    </span>
    """
  end

  attr :token, :map, required: true

  defp diff_token(assigns) do
    assigns = assign(assigns, :whitespace?, Regex.match?(~r/^\s+$/u, assigns.token.text))

    ~H"""
    <span class={["diff-token", @whitespace? && "diff-token-whitespace"]}>
      <.marked_text text={@token.text} marks={@token.marks} />
    </span>
    """
  end

  def short_hash(hash) when is_binary(hash), do: String.slice(hash, 0, 7)
  def short_hash(_), do: "—"

  def format_datetime(%DateTime{} = datetime),
    do: Calendar.strftime(datetime, "%d/%m/%Y às %H:%M")

  def format_datetime(_), do: "—"

  def status_label(:draft), do: "Rascunho"
  def status_label(:active), do: "Ativo"
  def status_label(:archived), do: "Arquivado"
  def status_label(status), do: to_string(status)

  defp alignment_class(node) do
    case get_in(node, ["attrs", "textAlign"]) do
      "center" -> "text-center"
      "right" -> "text-right"
      "justify" -> "text-justify"
      _ -> nil
    end
  end

  defp wrap_node(node), do: %{"type" => "doc", "content" => [node]}

  defp diff_block_class(:equal), do: "relative rounded-xl border border-slate-200 bg-white p-5"

  defp diff_block_class(:deleted),
    do: "relative rounded-xl border border-rose-200 bg-rose-50 p-5 pl-10"

  defp diff_block_class(:inserted),
    do: "relative rounded-xl border border-emerald-200 bg-emerald-50 p-5 pl-10"

  defp diff_block_class(:changed), do: "rounded-xl border border-amber-200 bg-amber-50 p-3"

  defp show_operation?(:eq, _side), do: true
  defp show_operation?(:del, :old), do: true
  defp show_operation?(:ins, :new), do: true
  defp show_operation?(_, _), do: false

  defp inline_diff_class(:del), do: "rounded bg-rose-200 px-0.5 text-rose-950 line-through"
  defp inline_diff_class(:ins), do: "rounded bg-emerald-200 px-0.5 text-emerald-950"
  defp inline_diff_class(_), do: nil
end

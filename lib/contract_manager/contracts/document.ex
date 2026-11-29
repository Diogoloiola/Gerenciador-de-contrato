defmodule ContractManager.Contracts.Document do
  @moduledoc false

  @max_bytes 1_500_000
  @max_depth 24
  @alignments ~w(left center right justify)
  @container_types ~w(doc paragraph blockquote bulletList orderedList listItem table tableRow tableCell tableHeader)
  @leaf_types ~w(horizontalRule hardBreak)
  @mark_types ~w(bold italic underline strike code link)

  def empty do
    %{"type" => "doc", "content" => [%{"type" => "paragraph"}]}
  end

  def decode_and_normalize(content) when is_binary(content) do
    with :ok <- validate_size(content),
         {:ok, decoded} <- Jason.decode(content) do
      normalize(decoded)
    else
      {:error, %Jason.DecodeError{}} -> {:error, :invalid_json}
      error -> error
    end
  end

  def decode_and_normalize(content) when is_map(content), do: normalize(content)
  def decode_and_normalize(_), do: {:error, :invalid_document}

  def normalize(document) do
    with {:ok, normalized} <- normalize_node(document, 0),
         true <- normalized["type"] == "doc" do
      {:ok, normalized}
    else
      false -> {:error, :invalid_document_root}
      error -> error
    end
  end

  def plain_text(document) do
    document
    |> text_parts()
    |> IO.iodata_to_binary()
    |> String.replace(~r/[ \t]+\n/u, "\n")
    |> String.replace(~r/\n{3,}/u, "\n\n")
    |> String.trim()
  end

  def empty?(document), do: plain_text(document) == ""

  defp validate_size(content) when byte_size(content) <= @max_bytes, do: :ok
  defp validate_size(_content), do: {:error, :document_too_large}

  defp normalize_node(_node, depth) when depth > @max_depth,
    do: {:error, :document_too_deep}

  defp normalize_node(%{"type" => "text", "text" => text} = node, _depth)
       when is_binary(text) do
    with {:ok, marks} <- normalize_marks(Map.get(node, "marks", [])) do
      normalized = %{"type" => "text", "text" => text}
      {:ok, if(marks == [], do: normalized, else: Map.put(normalized, "marks", marks))}
    end
  end

  defp normalize_node(%{"type" => "heading"} = node, depth) do
    attrs = Map.get(node, "attrs", %{})
    level = Map.get(attrs, "level", 1)

    if level in 1..3 do
      normalize_container(node, depth, %{"level" => level} |> maybe_alignment(attrs))
    else
      {:error, :invalid_heading_level}
    end
  end

  defp normalize_node(%{"type" => type} = node, depth) when type in @container_types do
    normalize_container(node, depth, allowed_attrs(type, Map.get(node, "attrs", %{})))
  end

  defp normalize_node(%{"type" => "codeBlock"} = node, depth) do
    normalize_container(node, depth, %{})
  end

  defp normalize_node(%{"type" => type}, _depth) when type in @leaf_types,
    do: {:ok, %{"type" => type}}

  defp normalize_node(_, _depth), do: {:error, :unsupported_document_node}

  defp normalize_container(%{"type" => type} = node, depth, attrs) do
    with {:ok, content} <- normalize_children(Map.get(node, "content", []), depth + 1) do
      normalized = %{"type" => type}
      normalized = if content == [], do: normalized, else: Map.put(normalized, "content", content)
      {:ok, if(attrs == %{}, do: normalized, else: Map.put(normalized, "attrs", attrs))}
    end
  end

  defp normalize_children(children, depth) when is_list(children) do
    Enum.reduce_while(children, {:ok, []}, fn child, {:ok, acc} ->
      case normalize_node(child, depth) do
        {:ok, normalized} -> {:cont, {:ok, [normalized | acc]}}
        error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, children} -> {:ok, Enum.reverse(children)}
      error -> error
    end
  end

  defp normalize_children(_, _depth), do: {:error, :invalid_document_content}

  defp normalize_marks(marks) when is_list(marks) do
    marks
    |> Enum.reduce_while({:ok, []}, fn mark, {:ok, acc} ->
      case normalize_mark(mark) do
        {:ok, normalized} -> {:cont, {:ok, [normalized | acc]}}
        error -> {:halt, error}
      end
    end)
    |> case do
      {:ok, normalized} -> {:ok, normalized |> Enum.uniq() |> Enum.sort_by(& &1["type"])}
      error -> error
    end
  end

  defp normalize_marks(_), do: {:error, :invalid_marks}

  defp normalize_mark(%{"type" => type}) when type in @mark_types and type != "link",
    do: {:ok, %{"type" => type}}

  defp normalize_mark(%{"type" => "link", "attrs" => %{"href" => href}} = mark)
       when is_binary(href) do
    if safe_url?(href) do
      target = get_in(mark, ["attrs", "target"])
      attrs = %{"href" => href}
      attrs = if target == "_blank", do: Map.put(attrs, "target", "_blank"), else: attrs
      {:ok, %{"type" => "link", "attrs" => attrs}}
    else
      {:error, :unsafe_link}
    end
  end

  defp normalize_mark(_), do: {:error, :unsupported_document_mark}

  defp allowed_attrs(type, attrs) when type in ~w(paragraph), do: maybe_alignment(%{}, attrs)
  defp allowed_attrs("orderedList", attrs), do: integer_attr(attrs, "start", 1, 1, 10_000)

  defp allowed_attrs(type, attrs) when type in ~w(tableCell tableHeader) do
    %{}
    |> put_integer_attr(attrs, "colspan", 1, 1, 100)
    |> put_integer_attr(attrs, "rowspan", 1, 1, 100)
    |> put_integer_list_attr(attrs, "colwidth")
  end

  defp allowed_attrs(_type, _attrs), do: %{}

  defp maybe_alignment(result, attrs) do
    case Map.get(attrs, "textAlign") do
      alignment when alignment in @alignments -> Map.put(result, "textAlign", alignment)
      _ -> result
    end
  end

  defp integer_attr(attrs, key, default, min, max) do
    value = Map.get(attrs, key, default)
    if is_integer(value) and value >= min and value <= max, do: %{key => value}, else: %{}
  end

  defp put_integer_attr(result, attrs, key, default, min, max) do
    value = Map.get(attrs, key, default)

    if is_integer(value) and value >= min and value <= max,
      do: Map.put(result, key, value),
      else: result
  end

  defp put_integer_list_attr(result, attrs, key) do
    case Map.get(attrs, key) do
      values when is_list(values) ->
        if Enum.all?(values, &(is_integer(&1) and &1 > 0 and &1 <= 5_000)),
          do: Map.put(result, key, values),
          else: result

      _ ->
        result
    end
  end

  defp safe_url?(href) do
    uri = URI.parse(String.trim(href))
    uri.scheme in ["http", "https", "mailto", "tel"] or (is_nil(uri.scheme) and is_nil(uri.host))
  end

  defp text_parts(%{"type" => "text", "text" => text}), do: text
  defp text_parts(%{"type" => "hardBreak"}), do: "\n"
  defp text_parts(%{"type" => "horizontalRule"}), do: "\n---\n"

  defp text_parts(%{"type" => type} = node) do
    separator =
      if type in ~w(paragraph heading listItem tableRow blockquote codeBlock), do: "\n", else: ""

    [Enum.map(Map.get(node, "content", []), &text_parts/1), separator]
  end

  defp text_parts(_), do: ""
end

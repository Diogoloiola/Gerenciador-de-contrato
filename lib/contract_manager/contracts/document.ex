defmodule ContractManager.Contracts.Document do
  @moduledoc false

  @max_bytes 15_000_000
  @max_xml_bytes 25_000_000
  @required_entries [~c"[Content_Types].xml", ~c"word/document.xml"]

  def decode_and_normalize(content) when is_binary(content) do
    with :ok <- validate_size(content),
         true <- docx_archive?(content),
         {:ok, entries} <- extract_entries(content),
         :ok <- validate_entries(entries) do
      {:ok, content}
    else
      false -> {:error, :invalid_docx}
      {:error, :einval} -> {:error, :invalid_docx}
      {:error, _reason} = error -> error
    end
  end

  def decode_and_normalize(_content), do: {:error, :invalid_docx}
  def normalize(content), do: decode_and_normalize(content)

  def plain_text(content) when is_binary(content) do
    with {:ok, entries} <- extract_entries(content),
         xml when is_binary(xml) <- entry(entries, ~c"word/document.xml") do
      xml
      |> text_tokens()
      |> Enum.map_join(&token_text/1)
      |> decode_xml_entities()
      |> String.replace_suffix("\n", "")
    else
      _ -> ""
    end
  end

  def plain_text(_content), do: ""
  def empty?(content), do: String.trim(plain_text(content)) == ""

  # Read only document text and structural separators, ignoring XML indentation.
  defp text_tokens(xml) do
    Regex.scan(
      ~r/<w:t\b[^>]*>.*?<\/w:t>|<w:(?:tab|br|cr|p)\b[^>]*\/>|<\/w:(?:p|tr|tc)>/su,
      xml
    )
  end

  defp token_text(["<w:tab" <> _]), do: "\t"
  defp token_text(["<w:t" <> _ = token]), do: String.replace(token, ~r/<[^>]+>/u, "")
  defp token_text(["</w:tc>"]), do: "\t"
  defp token_text([_separator]), do: "\n"

  defp validate_size(content) when byte_size(content) > @max_bytes,
    do: {:error, :document_too_large}

  defp validate_size(content) when byte_size(content) >= 100, do: :ok
  defp validate_size(_content), do: {:error, :invalid_docx}

  defp docx_archive?(<<"PK", _rest::binary>>), do: true
  defp docx_archive?(_content), do: false

  defp extract_entries(content) do
    with {:ok, table} <- :zip.table(content),
         :ok <- validate_archive_table(table),
         {:ok, entries} <-
           :zip.extract(content, [:memory, {:file_list, @required_entries}]) do
      {:ok, entries}
    end
  rescue
    _error -> {:error, :invalid_docx}
  catch
    :exit, _reason -> {:error, :invalid_docx}
  end

  defp validate_archive_table(table) do
    required_entries =
      for {:zip_file, name, file_info, _comment, _offset, _compressed_size} <- table,
          name in @required_entries do
        {name, elem(file_info, 1)}
      end

    names = Enum.map(required_entries, &elem(&1, 0))
    total_size = Enum.sum(Enum.map(required_entries, &elem(&1, 1)))

    if Enum.all?(@required_entries, &(&1 in names)) and total_size <= @max_xml_bytes,
      do: :ok,
      else: {:error, :invalid_docx}
  end

  defp validate_entries(entries) do
    with content_types when is_binary(content_types) <- entry(entries, ~c"[Content_Types].xml"),
         document_xml when is_binary(document_xml) <- entry(entries, ~c"word/document.xml"),
         true <- byte_size(content_types) + byte_size(document_xml) <= @max_xml_bytes,
         true <- String.contains?(content_types, "wordprocessingml.document"),
         true <- Regex.match?(~r/<(?:[[:alnum:]_-]+:)?document\b/u, document_xml) do
      :ok
    else
      _ -> {:error, :invalid_docx}
    end
  end

  defp entry(entries, name) do
    case List.keyfind(entries, name, 0) do
      {^name, data} -> data
      nil -> nil
    end
  end

  defp decode_xml_entities(text) do
    text
    |> String.replace("&lt;", "<")
    |> String.replace("&gt;", ">")
    |> String.replace("&quot;", "\"")
    |> String.replace("&apos;", "'")
    |> String.replace("&amp;", "&")
  end
end

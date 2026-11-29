defmodule ContractManager.Contracts.Diff do
  @moduledoc false

  alias ContractManager.Contracts.Document

  @word_diff_max_bytes 20_000
  @myers_max_tokens 1_000

  def compare(old_document, new_document) do
    old_blocks = Map.get(old_document, "content", [])
    new_blocks = Map.get(new_document, "content", [])
    script = bounded_difference(old_blocks, new_blocks)

    %{
      blocks: build_blocks(script),
      old_text: Document.plain_text(old_document),
      new_text: Document.plain_text(new_document),
      summary: summary(script)
    }
  end

  defp build_blocks(script), do: consume_script(script, []) |> Enum.reverse()

  defp consume_script([], acc), do: acc

  defp consume_script([{:eq, blocks} | rest], acc) do
    entries = Enum.map(blocks, &%{kind: :equal, old: &1, new: &1, inline: []})
    consume_script(rest, Enum.reverse(entries, acc))
  end

  defp consume_script([{:del, deleted}, {:ins, inserted} | rest], acc) do
    consume_script(rest, pair_changes(deleted, inserted, acc))
  end

  defp consume_script([{:ins, inserted}, {:del, deleted} | rest], acc) do
    consume_script(rest, pair_changes(deleted, inserted, acc))
  end

  defp consume_script([{:del, blocks} | rest], acc) do
    entries = Enum.map(blocks, &%{kind: :deleted, old: &1, new: nil, inline: []})
    consume_script(rest, Enum.reverse(entries, acc))
  end

  defp consume_script([{:ins, blocks} | rest], acc) do
    entries = Enum.map(blocks, &%{kind: :inserted, old: nil, new: &1, inline: []})
    consume_script(rest, Enum.reverse(entries, acc))
  end

  defp pair_changes(deleted, inserted, acc) do
    max_length = max(length(deleted), length(inserted))

    0..(max_length - 1)
    |> Enum.reduce(acc, fn index, entries ->
      old = Enum.at(deleted, index)
      new = Enum.at(inserted, index)
      [change_entry(old, new) | entries]
    end)
  end

  defp change_entry(nil, new), do: %{kind: :inserted, old: nil, new: new, inline: []}
  defp change_entry(old, nil), do: %{kind: :deleted, old: old, new: nil, inline: []}

  defp change_entry(old, new) do
    %{
      kind: :changed,
      old: old,
      new: new,
      inline: inline_difference(old, new)
    }
  end

  defp inline_difference(old, new) do
    old_segments = inline_segments(old)
    new_segments = inline_segments(new)

    tokenizer =
      if word_diff?(old, new, old_segments, new_segments),
        do: &word_tokens/1,
        else: &line_tokens/1

    bounded_difference(tokenizer.(old_segments), tokenizer.(new_segments))
  end

  defp bounded_difference(old_tokens, new_tokens) do
    if length(old_tokens) + length(new_tokens) <= @myers_max_tokens do
      List.myers_difference(old_tokens, new_tokens)
    else
      coarse_difference(old_tokens, new_tokens)
    end
  end

  defp coarse_difference(old_tokens, new_tokens) do
    {prefix, old_rest, new_rest} = take_common(old_tokens, new_tokens, [])

    {suffix_reversed, old_middle_reversed, new_middle_reversed} =
      take_common(Enum.reverse(old_rest), Enum.reverse(new_rest), [])

    [
      {:eq, prefix},
      {:del, Enum.reverse(old_middle_reversed)},
      {:ins, Enum.reverse(new_middle_reversed)},
      {:eq, Enum.reverse(suffix_reversed)}
    ]
    |> Enum.reject(fn {_operation, tokens} -> tokens == [] end)
  end

  defp take_common([token | old], [token | new], common) do
    take_common(old, new, [token | common])
  end

  defp take_common(old, new, common), do: {Enum.reverse(common), old, new}

  defp word_diff?(old, new, old_segments, new_segments) do
    old["type"] != "codeBlock" and new["type"] != "codeBlock" and
      segments_size(old_segments) + segments_size(new_segments) <= @word_diff_max_bytes
  end

  defp word_tokens(segments) do
    segments
    |> Enum.flat_map(fn %{text: text, marks: marks} ->
      Regex.scan(~r/\s+|[\p{L}\p{N}_]+|[^\s\p{L}\p{N}_]/u, text)
      |> Enum.map(fn [token] -> %{text: token, marks: marks} end)
    end)
  end

  defp line_tokens(segments) do
    Enum.flat_map(segments, fn %{text: text, marks: marks} ->
      Regex.scan(~r/[^\n]*\n|[^\n]+/u, text)
      |> Enum.map(fn [line] -> %{text: line, marks: marks} end)
    end)
  end

  defp segments_size(segments) do
    Enum.reduce(segments, 0, fn segment, size -> size + byte_size(segment.text) end)
  end

  defp inline_segments(%{"type" => "text", "text" => text} = node),
    do: [%{text: text, marks: Map.get(node, "marks", [])}]

  defp inline_segments(%{"type" => "hardBreak"}), do: [%{text: "\n", marks: []}]

  defp inline_segments(node) when is_map(node) do
    node
    |> Map.get("content", [])
    |> Enum.flat_map(&inline_segments/1)
  end

  defp inline_segments(_), do: []

  defp summary(script) do
    Enum.reduce(script, %{added: 0, removed: 0, unchanged: 0}, fn
      {:eq, blocks}, acc -> Map.update!(acc, :unchanged, &(&1 + length(blocks)))
      {:ins, blocks}, acc -> Map.update!(acc, :added, &(&1 + length(blocks)))
      {:del, blocks}, acc -> Map.update!(acc, :removed, &(&1 + length(blocks)))
    end)
  end
end

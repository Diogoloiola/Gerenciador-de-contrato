defmodule ContractManager.Contracts.Diff do
  @moduledoc false

  alias ContractManager.Contracts.Document

  @myers_max_lines 4_000

  def compare(old_document, new_document) do
    old_text = Document.plain_text(old_document)
    new_text = Document.plain_text(new_document)

    %{
      old_text: old_text,
      new_text: new_text,
      summary: summary(old_text, new_text)
    }
  end

  defp summary(old_text, new_text) do
    old_lines = lines(old_text)
    new_lines = lines(new_text)

    script =
      if length(old_lines) + length(new_lines) <= @myers_max_lines do
        List.myers_difference(old_lines, new_lines)
      else
        [{:del, old_lines}, {:ins, new_lines}]
      end

    Enum.reduce(script, %{added: 0, removed: 0, unchanged: 0}, fn
      {:eq, values}, acc -> Map.update!(acc, :unchanged, &(&1 + length(values)))
      {:ins, values}, acc -> Map.update!(acc, :added, &(&1 + length(values)))
      {:del, values}, acc -> Map.update!(acc, :removed, &(&1 + length(values)))
    end)
  end

  defp lines(""), do: []
  defp lines(text), do: String.split(text, "\n")
end

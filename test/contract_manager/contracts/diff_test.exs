defmodule ContractManager.Contracts.DiffTest do
  use ExUnit.Case, async: true

  import ContractManager.ContractsFixtures

  alias ContractManager.Contracts.Diff

  test "returns unchanged blocks for identical documents" do
    diff = Diff.compare(document(), document())
    assert [%{kind: :equal}] = diff.blocks
    assert diff.summary == %{added: 0, removed: 0, unchanged: 1}
  end

  test "identifies word-level replacements" do
    old = document("O prazo será de 30 dias após a emissão.")
    new = document("O prazo será de 60 dias após o recebimento.")
    diff = Diff.compare(old, new)

    assert [%{kind: :changed, inline: script}] = diff.blocks
    deleted = for {:del, tokens} <- script, token <- tokens, do: token.text
    inserted = for {:ins, tokens} <- script, token <- tokens, do: token.text
    assert "30" in deleted
    assert "emissão" in deleted
    assert "60" in inserted
    assert "recebimento" in inserted
  end

  test "identifies inserted and removed paragraphs" do
    old = %{"type" => "doc", "content" => paragraph_nodes(["Um", "Dois", "Três"])}
    new = %{"type" => "doc", "content" => paragraph_nodes(["Um", "Novo", "Três"])}

    assert Enum.any?(Diff.compare(old, new).blocks, &(&1.kind == :changed))
  end

  test "uses line-level operations for large code blocks" do
    old = code_document(Enum.map_join(1..2_000, "\n", &"old line #{&1}"))
    new = code_document(Enum.map_join(1..2_000, "\n", &"new line #{&1}"))

    assert [%{kind: :changed, inline: script}] = Diff.compare(old, new).blocks
    assert length(script) == 2
  end

  defp paragraph_nodes(values) do
    Enum.map(values, fn value ->
      %{"type" => "paragraph", "content" => [%{"type" => "text", "text" => value}]}
    end)
  end

  defp code_document(text) do
    %{
      "type" => "doc",
      "content" => [
        %{"type" => "codeBlock", "content" => [%{"type" => "text", "text" => text}]}
      ]
    }
  end
end

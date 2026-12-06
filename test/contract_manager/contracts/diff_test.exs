defmodule ContractManager.Contracts.DiffTest do
  use ExUnit.Case, async: true

  import ContractManager.ContractsFixtures

  alias ContractManager.Contracts.Diff

  test "returns unchanged lines for identical DOCX documents" do
    diff = Diff.compare(document(), document())

    assert diff.old_text == diff.new_text
    assert diff.summary == %{added: 0, removed: 0, unchanged: 1}
  end

  test "identifies changed text extracted from DOCX documents" do
    old = document("O prazo será de 30 dias após a emissão.")
    new = document("O prazo será de 60 dias após o recebimento.")
    diff = Diff.compare(old, new)

    assert diff.old_text =~ "30 dias"
    assert diff.new_text =~ "60 dias"
    assert diff.summary == %{added: 1, removed: 1, unchanged: 0}
  end

  test "keeps comparison bounded for large documents" do
    old = document(Enum.map_join(1..2_100, "\n", &"old line #{&1}"))
    new = document(Enum.map_join(1..2_100, "\n", &"new line #{&1}"))
    diff = Diff.compare(old, new)

    assert diff.summary.added == 2_100
    assert diff.summary.removed == 2_100
  end

  test "detects changes consisting only of spaces or blank lines" do
    for text <- [" Texto", "Texto ", "Texto\t", "\nTexto", "Texto\n", "Texto\n\n\n"] do
      diff = Diff.compare(document("Texto"), document(text))

      assert diff.new_text == text
      assert diff.summary.added > 0
    end
  end
end

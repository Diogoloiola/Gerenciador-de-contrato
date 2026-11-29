defmodule ContractManager.Contracts.DocumentTest do
  use ExUnit.Case, async: true

  import ContractManager.ContractsFixtures

  alias ContractManager.Contracts.Document

  test "validates DOCX and extracts text from word/document.xml" do
    content = document("Cláusula & condições")

    assert {:ok, ^content} = Document.normalize(content)
    assert Document.plain_text(content) == "Cláusula & condições"
  end

  test "accepts the standard WordprocessingML namespace" do
    content = document("Documento OOXML")

    assert {:ok, ^content} = Document.decode_and_normalize(content)
  end

  test "rejects data that is not an OOXML ZIP archive" do
    assert {:error, :invalid_docx} = Document.normalize("not-a-docx")
  end

  test "rejects ZIP archives without the required DOCX entries" do
    {:ok, {_filename, archive}} =
      :zip.create(~c"invalid.docx", [{~c"other.txt", "invalid"}], [:memory])

    assert {:error, _reason} = Document.normalize(archive)
  end
end

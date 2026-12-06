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

  test "preserves spaces, tabs and blank lines without including XML indentation" do
    text = "\n\n  Cláusula  primeira \t\n\n\n\tSegunda cláusula  \n\n"

    assert Document.plain_text(document(text)) == text
    assert Document.empty?(document(" \t\n\n"))
  end

  test "preserves empty paragraphs and explicit breaks and tabs" do
    {:ok, entries} = :zip.extract(document(), [:memory])

    xml = """
    <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
      <w:body>
        <w:p/>
        <w:p><w:r><w:t xml:space="preserve">  Texto  </w:t><w:tab/><w:t>final </w:t><w:br/><w:cr/></w:r></w:p>
        <w:p></w:p>
        <w:p/>
      </w:body>
    </w:document>
    """

    entries = List.keyreplace(entries, ~c"word/document.xml", 0, {~c"word/document.xml", xml})
    {:ok, {_filename, content}} = :zip.create(~c"spaces.docx", entries, [:memory])

    assert Document.plain_text(content) == "\n  Texto  \tfinal \n\n\n\n"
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

defmodule ContractManager.ContractsFixtures do
  alias ContractManager.Accounts.Scope
  alias ContractManager.Contracts

  def document(text \\ "O prazo para pagamento será de 30 dias.") do
    content_types = """
    <?xml version="1.0" encoding="UTF-8"?>
    <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
      <Override PartName="/word/document.xml"
        ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
    </Types>
    """

    document_xml = """
    <?xml version="1.0" encoding="UTF-8"?>
    <w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
      <w:body><w:p><w:r><w:t>#{xml_escape(text)}</w:t></w:r></w:p></w:body>
    </w:document>
    """

    {:ok, {_filename, bytes}} =
      :zip.create(
        ~c"contract.docx",
        [
          {~c"[Content_Types].xml", content_types},
          {~c"word/document.xml", document_xml}
        ],
        [:memory]
      )

    bytes
  end

  def contract_fixture(user, attrs \\ %{}) do
    attrs =
      Map.merge(
        %{
          name: "Contrato de Prestação de Serviços",
          content: document(),
          message: "Versão inicial"
        },
        attrs
      )

    {:ok, contract} = Contracts.create_contract(Scope.for_user(user), attrs)
    contract
  end

  defp xml_escape(text) do
    text
    |> String.replace("&", "&amp;")
    |> String.replace("<", "&lt;")
    |> String.replace(">", "&gt;")
    |> String.replace("\"", "&quot;")
    |> String.replace("'", "&apos;")
  end
end

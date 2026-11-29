defmodule ContractManager.ContractsFixtures do
  alias ContractManager.Accounts.Scope
  alias ContractManager.Contracts

  def document(text \\ "O prazo para pagamento será de 30 dias.") do
    %{
      "type" => "doc",
      "content" => [
        %{
          "type" => "paragraph",
          "content" => [%{"type" => "text", "text" => text}]
        }
      ]
    }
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
end

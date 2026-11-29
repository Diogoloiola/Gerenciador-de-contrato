defmodule ContractManager.ContractsTest do
  use ContractManager.DataCase, async: false

  import ContractManager.AccountsFixtures
  import ContractManager.ContractsFixtures

  alias ContractManager.Accounts.Scope
  alias ContractManager.Contracts
  alias ContractManager.Contracts.{ContractBlob, ContractVersion}
  alias ContractManager.Repo

  setup do
    user = user_fixture()
    %{user: user, scope: Scope.for_user(user)}
  end

  describe "contract repositories" do
    test "creates the contract and its first immutable snapshot atomically", %{scope: scope} do
      assert {:ok, contract} =
               Contracts.create_contract(scope, %{
                 name: "Contrato Principal",
                 content: document(),
                 message: "Versão inicial"
               })

      assert contract.current_version.version_number == 1
      assert contract.current_version.parent_version_id == nil
      assert contract.current_version.author_id == scope.user.id
      assert byte_size(contract.current_version.content_hash) == 64
      assert byte_size(contract.current_version.version_hash) == 64
      assert Repo.aggregate(ContractBlob, :count) == 1

      blob = Repo.get!(ContractBlob, contract.current_version.content_hash)
      assert blob.compressed_size < blob.byte_size

      assert {:ok, fetched} = Contracts.fetch_contract(scope, contract.id)
      assert fetched.current_version_id == contract.current_version.id
      assert fetched.current_version.content == contract.current_version.content
    end

    test "creates a child version and preserves its parent", %{user: user, scope: scope} do
      contract = contract_fixture(user)
      first = contract.current_version

      assert {:ok, second} =
               Contracts.create_version(scope, contract.id, %{
                 base_version_id: first.id,
                 content: document("O prazo para pagamento será de 60 dias."),
                 message: "Atualização do prazo"
               })

      assert second.version_number == 2
      assert second.parent_version_id == first.id
      assert second.content_hash != first.content_hash
      assert second.version_hash != first.version_hash
      assert {:ok, persisted_first} = Contracts.fetch_version(scope, contract.id, first.id)
      assert persisted_first.content == first.content

      assert {:ok, fetched} = Contracts.fetch_contract(scope, contract.id)
      assert fetched.current_version_id == second.id
    end

    test "does not create a version for identical normalized content", %{user: user, scope: scope} do
      contract = contract_fixture(user)

      assert {:error, :unchanged} =
               Contracts.create_version(scope, contract.id, %{
                 base_version_id: contract.current_version.id,
                 content: contract.current_version.content,
                 message: "Sem mudança"
               })

      assert Repo.aggregate(ContractVersion, :count) == 1
    end

    test "rejects an edit based on a stale version", %{user: user, scope: scope} do
      contract = contract_fixture(user)
      first = contract.current_version

      assert {:ok, second} =
               Contracts.create_version(scope, contract.id, %{
                 base_version_id: first.id,
                 content: document("Conteúdo de A"),
                 message: "Alteração A"
               })

      assert {:error, {:conflict, conflict}} =
               Contracts.create_version(scope, contract.id, %{
                 base_version_id: first.id,
                 content: document("Conteúdo de B"),
                 message: "Alteração B"
               })

      assert conflict.current_version_id == second.id
      assert conflict.version_number == 2
      assert Repo.aggregate(ContractVersion, :count) == 2
    end

    test "serializes two writers and accepts only one base version", %{user: user, scope: scope} do
      contract = contract_fixture(user)
      base_id = contract.current_version.id

      results =
        ["Alteração concorrente A", "Alteração concorrente B"]
        |> Task.async_stream(
          fn text ->
            Contracts.create_version(scope, contract.id, %{
              base_version_id: base_id,
              content: document(text),
              message: text
            })
          end,
          max_concurrency: 2,
          timeout: :infinity
        )
        |> Enum.map(fn {:ok, result} -> result end)

      assert Enum.count(results, &match?({:ok, _}, &1)) == 1
      assert Enum.count(results, &match?({:error, {:conflict, _}}, &1)) == 1
      assert Repo.aggregate(ContractVersion, :count) == 2
    end

    test "restoring creates a new commit whose parent is the current version", %{
      user: user,
      scope: scope
    } do
      contract = contract_fixture(user)
      first = contract.current_version

      {:ok, second} =
        Contracts.create_version(scope, contract.id, %{
          base_version_id: first.id,
          content: document("Segunda versão"),
          message: "Segunda"
        })

      assert {:ok, restored} =
               Contracts.restore_version(scope, contract.id, first.id, %{
                 base_version_id: second.id
               })

      assert restored.version_number == 3
      assert restored.parent_version_id == second.id
      assert restored.content_hash == first.content_hash
      assert restored.version_hash != first.version_hash
      assert restored.metadata["restored_from_version_id"] == first.id
      assert Repo.aggregate(ContractBlob, :count) == 2
    end

    test "verifies every hash in the chain", %{user: user, scope: scope} do
      contract = contract_fixture(user)

      {:ok, _second} =
        Contracts.create_version(scope, contract.id, %{
          base_version_id: contract.current_version.id,
          content: document("Nova redação"),
          message: "Nova redação"
        })

      assert {:ok, verification} = Contracts.verify_history(scope, contract.id)
      assert Enum.all?(verification, & &1.valid?)
    end

    test "database rejects mutation of an existing version", %{user: user} do
      version = contract_fixture(user).current_version

      assert_raise Postgrex.Error, ~r/contract versions are immutable/, fn ->
        Repo.transaction(fn ->
          version
          |> Ecto.Changeset.change(message: "Tentativa de sobrescrita")
          |> Repo.update!()
        end)
      end

      assert Repo.get!(ContractVersion, version.id).message == "Versão inicial"
    end

    test "database deduplicates and protects content-addressed blobs", %{user: user} do
      first_contract = contract_fixture(user)
      second_contract = contract_fixture(user, %{name: "Outro contrato"})

      assert first_contract.current_version.content_hash ==
               second_contract.current_version.content_hash

      assert Repo.aggregate(ContractBlob, :count) == 1

      blob = Repo.get!(ContractBlob, first_contract.current_version.content_hash)

      assert_raise Postgrex.Error, ~r/contract blobs are immutable/, fn ->
        Repo.transaction(fn ->
          blob
          |> Ecto.Changeset.change(data: <<0>>)
          |> Repo.update!()
        end)
      end
    end

    test "viewer can read but cannot create", %{user: user} do
      user = user |> Ecto.Changeset.change(role: :viewer) |> Repo.update!()
      scope = Scope.for_user(user)

      assert {:ok, []} = Contracts.list_contracts(scope)

      assert {:error, :unauthorized} =
               Contracts.create_contract(scope, %{name: "Bloqueado", content: document()})
    end
  end
end

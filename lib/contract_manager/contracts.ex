defmodule ContractManager.Contracts do
  @moduledoc """
  Contract repositories and their immutable document versions.
  """

  import Ecto.Query

  alias Ecto.Multi
  alias ContractManager.Accounts.Scope

  alias ContractManager.Contracts.{
    Contract,
    ContractBlob,
    ContractVersion,
    Diff,
    Document,
    Hasher,
    Policy
  }

  alias ContractManager.Repo

  @hash_schema 1
  @document_schema 1

  def allowed?(%Scope{} = scope, action), do: Policy.allowed?(scope, action)

  def list_contracts(%Scope{} = scope) do
    with :ok <- Policy.authorize(scope, :index) do
      query =
        from contract in Contract,
          join: version in ContractVersion,
          on: version.id == contract.current_version_id,
          join: author in assoc(version, :author),
          order_by: [desc: contract.updated_at, asc: contract.name],
          select: %{
            id: contract.id,
            name: contract.name,
            status: contract.status,
            current_version_id: version.id,
            version_number: version.version_number,
            version_hash: version.version_hash,
            message: version.message,
            updated_at: version.inserted_at,
            author_email: author.email
          }

      {:ok, Repo.all(query)}
    end
  end

  def fetch_contract(%Scope{} = scope, id) do
    with :ok <- Policy.authorize(scope, :show),
         %Contract{} = contract <- contract_with_current_version_query(id) |> Repo.one() do
      {:ok, hydrate_current_version(contract)}
    else
      nil -> {:error, :not_found}
      error -> error
    end
  end

  def fetch_version(%Scope{} = scope, contract_id, version_id) do
    with :ok <- Policy.authorize(scope, :show),
         %ContractVersion{} = version <- version_query(contract_id, version_id) |> Repo.one() do
      {:ok, hydrate_version(version)}
    else
      nil -> {:error, :not_found}
      error -> error
    end
  end

  def list_versions(%Scope{} = scope, contract_id, opts \\ []) do
    with :ok <- Policy.authorize(scope, :history) do
      limit = opts |> Keyword.get(:limit, 50) |> min(100)
      before_version = Keyword.get(opts, :before_version)

      query =
        from version in ContractVersion,
          join: author in assoc(version, :author),
          left_join: parent in assoc(version, :parent_version),
          where: version.contract_id == ^contract_id,
          order_by: [desc: version.version_number],
          limit: ^limit,
          select: %{
            id: version.id,
            contract_id: version.contract_id,
            version_number: version.version_number,
            message: version.message,
            content_hash: version.content_hash,
            version_hash: version.version_hash,
            metadata: version.metadata,
            inserted_at: version.inserted_at,
            author_id: author.id,
            author_email: author.email,
            parent_version_id: parent.id,
            parent_version_hash: parent.version_hash
          }

      {:ok, query |> before_version(before_version) |> Repo.all()}
    end
  end

  def list_version_options(%Scope{} = scope, contract_id) do
    with :ok <- Policy.authorize(scope, :compare) do
      query =
        from version in ContractVersion,
          where: version.contract_id == ^contract_id,
          order_by: [desc: version.version_number],
          select: %{
            id: version.id,
            version_number: version.version_number,
            version_hash: version.version_hash
          }

      {:ok, Repo.all(query)}
    end
  end

  def create_contract(%Scope{} = scope, attrs) do
    with :ok <- Policy.authorize(scope, :create),
         {:ok, document} <- document_from_attrs(attrs) do
      operation = initial_operation(scope, attrs, document)

      operation
      |> build_create_transaction()
      |> Repo.transact()
      |> handle_create_result()
    end
  end

  def create_version(%Scope{} = scope, contract_id, attrs) do
    with :ok <- Policy.authorize(scope, :edit),
         {:ok, document} <- document_from_attrs(attrs),
         {:ok, base_version_id} <- fetch_uuid(attrs, :base_version_id) do
      operation = %{
        scope: scope,
        contract_id: contract_id,
        base_version_id: base_version_id,
        document: document,
        blob_changeset: ContractBlob.build(document),
        content_hash: Hasher.content_hash(document),
        message: optional_string(attrs, :message),
        metadata: metadata_from_attrs(attrs),
        inserted_at: DateTime.utc_now(:second)
      }

      operation
      |> build_version_transaction()
      |> Repo.transact()
      |> handle_version_result()
    end
  end

  def restore_version(%Scope{} = scope, contract_id, version_id, attrs) do
    with :ok <- Policy.authorize(scope, :restore),
         {:ok, version} <- fetch_version(scope, contract_id, version_id) do
      message =
        optional_string(attrs, :message) ||
          "Restaurado conteúdo da versão v#{version.version_number}"

      metadata =
        default_metadata()
        |> Map.put("restored_from_version_id", version.id)
        |> Map.put("restored_from_version_number", version.version_number)

      create_version(scope, contract_id, %{
        content: version.content,
        base_version_id: value(attrs, :base_version_id),
        message: message,
        metadata: metadata
      })
    end
  end

  def compare_versions(%Scope{} = scope, contract_id, old_id, new_id) do
    with :ok <- Policy.authorize(scope, :compare),
         {:ok, old_version} <- fetch_version(scope, contract_id, old_id),
         {:ok, new_version} <- fetch_version(scope, contract_id, new_id) do
      {:ok,
       %{
         old_version: old_version,
         new_version: new_version,
         diff: Diff.compare(old_version.content, new_version.content)
       }}
    end
  end

  def change_status(%Scope{} = scope, contract_id, status) do
    with :ok <- Policy.authorize(scope, :change_status),
         %Contract{} = contract <- Repo.get(Contract, contract_id) do
      contract
      |> Contract.status_changeset(%{status: status})
      |> Repo.update()
    else
      nil -> {:error, :not_found}
      error -> error
    end
  end

  def verify_history(%Scope{} = scope, contract_id) do
    with :ok <- Policy.authorize(scope, :history) do
      versions =
        ContractVersion
        |> where([version], version.contract_id == ^contract_id)
        |> order_by([version], asc: version.version_number)
        |> preload([:parent_version, :blob])
        |> Repo.all()

      {:ok, Enum.map(versions, &(hydrate_version(&1) |> verify_version()))}
    end
  end

  defp build_create_transaction(operation) do
    Multi.new()
    |> add_blob_step(operation)
    |> add_contract_step(operation)
    |> add_initial_version_step(operation)
  end

  defp add_blob_step(multi, operation) do
    Multi.insert(multi, :blob, operation.blob_changeset,
      on_conflict: :nothing,
      conflict_target: :hash
    )
  end

  defp add_contract_step(multi, operation) do
    Multi.insert(multi, :contract, initial_contract_changeset(operation))
  end

  defp add_initial_version_step(multi, operation) do
    Multi.insert(multi, :version, initial_version_changeset(operation))
  end

  defp initial_operation(scope, attrs, document) do
    contract_id = Ecto.UUID.generate()
    version_id = Ecto.UUID.generate()
    inserted_at = DateTime.utc_now(:second)
    content_hash = Hasher.content_hash(document)
    message = optional_string(attrs, :message) || "Versão inicial"
    metadata = metadata_from_attrs(attrs)

    version_hash =
      calculate_version_hash(%{
        contract_id: contract_id,
        version_number: 1,
        parent_version_hash: nil,
        content_hash: content_hash,
        author_id: scope.user.id,
        inserted_at: inserted_at,
        message: message,
        metadata: metadata
      })

    %{
      scope: scope,
      contract_id: contract_id,
      version_id: version_id,
      name: value(attrs, :name),
      document: document,
      blob_changeset: ContractBlob.build(document),
      content_hash: content_hash,
      version_hash: version_hash,
      message: message,
      metadata: metadata,
      inserted_at: inserted_at
    }
  end

  defp initial_contract_changeset(operation) do
    %Contract{id: operation.contract_id}
    |> Contract.create_changeset(%{name: operation.name})
    |> Contract.repository_changeset(%{
      status: :draft,
      current_version_id: operation.version_id
    })
  end

  defp initial_version_changeset(operation) do
    %ContractVersion{id: operation.version_id}
    |> ContractVersion.commit_changeset(%{
      contract_id: operation.contract_id,
      version_number: 1,
      parent_version_id: nil,
      author_id: operation.scope.user.id,
      message: operation.message,
      content: operation.document,
      content_hash: operation.content_hash,
      version_hash: operation.version_hash,
      metadata: operation.metadata,
      inserted_at: operation.inserted_at
    })
  end

  defp build_version_transaction(operation) do
    Multi.new()
    |> add_lock_contract_step(operation)
    |> add_current_version_step()
    |> add_validate_base_step(operation)
    |> add_blob_step(operation)
    |> add_commit_data_step(operation)
    |> add_insert_version_step(operation)
    |> add_move_current_version_step()
  end

  defp add_lock_contract_step(multi, operation) do
    Multi.run(multi, :contract, fn repo, _changes ->
      lock_contract(repo, operation.contract_id)
    end)
  end

  defp add_current_version_step(multi) do
    Multi.run(multi, :current_version, fn repo, %{contract: contract} ->
      fetch_current_version(repo, contract)
    end)
  end

  defp add_validate_base_step(multi, operation) do
    Multi.run(multi, :base, fn _repo, %{current_version: current_version} ->
      validate_base_version(current_version, operation)
    end)
  end

  defp add_commit_data_step(multi, operation) do
    Multi.run(multi, :commit_data, fn _repo, changes ->
      {:ok, build_commit_data(changes, operation)}
    end)
  end

  defp add_insert_version_step(multi, operation) do
    Multi.insert(multi, :version, fn %{commit_data: commit_data} ->
      build_version_changeset(commit_data, operation)
    end)
  end

  defp add_move_current_version_step(multi) do
    Multi.update(multi, :updated_contract, fn %{contract: contract, version: version} ->
      Contract.current_version_changeset(contract, version.id)
    end)
  end

  defp lock_contract(repo, contract_id) do
    query = from contract in Contract, where: contract.id == ^contract_id, lock: "FOR UPDATE"

    case repo.one(query) do
      nil -> {:error, :not_found}
      contract -> {:ok, contract}
    end
  end

  defp fetch_current_version(repo, contract) do
    case repo.get(ContractVersion, contract.current_version_id) do
      nil -> {:error, :invalid_current_version}
      version -> {:ok, version}
    end
  end

  defp validate_base_version(current_version, operation) do
    cond do
      current_version.id != operation.base_version_id ->
        {:error,
         {:conflict,
          %{
            current_version_id: current_version.id,
            version_number: current_version.version_number
          }}}

      current_version.content_hash == operation.content_hash ->
        {:error, :unchanged}

      true ->
        {:ok, operation.base_version_id}
    end
  end

  defp build_commit_data(%{contract: contract, current_version: parent}, operation) do
    version_number = parent.version_number + 1

    version_hash =
      calculate_version_hash(%{
        contract_id: contract.id,
        version_number: version_number,
        parent_version_hash: parent.version_hash,
        content_hash: operation.content_hash,
        author_id: operation.scope.user.id,
        inserted_at: operation.inserted_at,
        message: operation.message,
        metadata: operation.metadata
      })

    %{
      id: Ecto.UUID.generate(),
      contract_id: contract.id,
      version_number: version_number,
      parent_version_id: parent.id,
      version_hash: version_hash
    }
  end

  defp build_version_changeset(commit_data, operation) do
    %ContractVersion{id: commit_data.id}
    |> ContractVersion.commit_changeset(%{
      contract_id: commit_data.contract_id,
      version_number: commit_data.version_number,
      parent_version_id: commit_data.parent_version_id,
      author_id: operation.scope.user.id,
      message: operation.message,
      content: operation.document,
      content_hash: operation.content_hash,
      version_hash: commit_data.version_hash,
      metadata: operation.metadata,
      inserted_at: operation.inserted_at
    })
  end

  defp document_from_attrs(attrs) do
    attrs
    |> value(:content)
    |> Document.decode_and_normalize()
  end

  defp calculate_version_hash(attrs) do
    attrs
    |> Map.put(:hash_schema, @hash_schema)
    |> Hasher.version_hash()
  end

  defp default_metadata do
    %{
      "document_format" => "docx",
      "document_schema" => @document_schema,
      "hash_schema" => @hash_schema
    }
  end

  defp metadata_from_attrs(attrs) do
    case value(attrs, :metadata) do
      metadata when is_map(metadata) -> Map.merge(default_metadata(), metadata)
      _ -> default_metadata()
    end
  end

  defp verify_version(version) do
    content_valid? = Hasher.content_hash(version.content) == version.content_hash

    expected =
      calculate_version_hash(%{
        contract_id: version.contract_id,
        version_number: version.version_number,
        parent_version_hash: version.parent_version && version.parent_version.version_hash,
        content_hash: version.content_hash,
        author_id: version.author_id,
        inserted_at: version.inserted_at,
        message: version.message,
        metadata: version.metadata
      })

    version_valid? = expected == version.version_hash

    %{
      version_id: version.id,
      content_valid?: content_valid?,
      version_valid?: version_valid?,
      valid?: content_valid? and version_valid?
    }
  end

  defp contract_with_current_version_query(id) do
    from contract in Contract,
      where: contract.id == ^id,
      preload: [current_version: [:author, :parent_version, :blob]]
  end

  defp before_version(query, nil), do: query

  defp before_version(query, version_number) when is_integer(version_number) do
    where(query, [version], version.version_number < ^version_number)
  end

  defp version_query(contract_id, version_id) do
    from version in ContractVersion,
      where: version.contract_id == ^contract_id and version.id == ^version_id,
      preload: [:author, :parent_version, :blob]
  end

  defp hydrate_current_version(%Contract{current_version: version} = contract) do
    %{contract | current_version: hydrate_version(version)}
  end

  defp hydrate_version(%ContractVersion{blob: %ContractBlob{} = blob} = version) do
    %{version | content: ContractBlob.document!(blob)}
  end

  defp handle_create_result({:ok, %{contract: contract, version: version}}),
    do: {:ok, %{contract | current_version: version}}

  defp handle_create_result({:error, _step, reason, _changes}), do: {:error, reason}

  defp handle_version_result({:ok, %{version: version}}), do: {:ok, version}
  defp handle_version_result({:error, _step, reason, _changes}), do: {:error, reason}

  defp fetch_uuid(attrs, key) do
    case Ecto.UUID.cast(value(attrs, key)) do
      {:ok, uuid} -> {:ok, uuid}
      :error -> {:error, :invalid_base_version}
    end
  end

  defp optional_string(attrs, key) do
    case value(attrs, key) do
      value when is_binary(value) ->
        if String.trim(value) == "", do: nil, else: String.trim(value)

      _ ->
        nil
    end
  end

  defp value(attrs, key) when is_map(attrs),
    do: Map.get(attrs, key, Map.get(attrs, to_string(key)))
end

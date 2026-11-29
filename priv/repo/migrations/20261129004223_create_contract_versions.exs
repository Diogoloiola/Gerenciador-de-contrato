defmodule ContractManager.Repo.Migrations.CreateContractVersions do
  use Ecto.Migration

  def change do
    create table(:contract_versions, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :contract_id, references(:contracts, type: :binary_id, on_delete: :nothing), null: false

      add :version_number, :integer, null: false
      add :parent_version_id, :binary_id

      add :author_id, references(:users, type: :binary_id, on_delete: :nothing), null: false

      add :message, :text
      add :content, :map, null: false
      add :plain_text, :text, null: false
      add :content_hash, :string, size: 64, null: false
      add :version_hash, :string, size: 64, null: false
      add :metadata, :map, null: false, default: %{}

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create index(:contract_versions, [:contract_id])
    create index(:contract_versions, [:parent_version_id])
    create index(:contract_versions, [:author_id])
    create index(:contract_versions, [:content_hash])
    create index(:contract_versions, [:contract_id, :inserted_at])
    create unique_index(:contract_versions, [:contract_id, :version_number])
    create unique_index(:contract_versions, [:version_hash])
    create unique_index(:contract_versions, [:id, :contract_id])

    create constraint(:contract_versions, :contract_versions_number_must_be_positive,
             check: "version_number > 0"
           )

    create constraint(:contract_versions, :contract_versions_parent_matches_number,
             check:
               "(version_number = 1 AND parent_version_id IS NULL) OR " <>
                 "(version_number > 1 AND parent_version_id IS NOT NULL)"
           )
  end
end

defmodule ContractManager.Repo.Migrations.CreateContracts do
  use Ecto.Migration

  def change do
    create table(:contracts, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :status, :string, null: false, default: "draft"
      add :current_version_id, :binary_id, null: false

      timestamps(type: :utc_datetime)
    end

    create index(:contracts, [:current_version_id])
    create index(:contracts, [:status])

    create constraint(:contracts, :contracts_status_must_be_valid,
             check: "status IN ('draft', 'active', 'archived')"
           )
  end
end

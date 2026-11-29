defmodule ContractManager.Contracts.Contract do
  use Ecto.Schema
  import Ecto.Changeset

  alias ContractManager.Contracts.ContractVersion

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "contracts" do
    field :name, :string
    field :status, Ecto.Enum, values: [:draft, :active, :archived], default: :draft
    field :current_version_id, :binary_id

    belongs_to :current_version, ContractVersion,
      define_field: false,
      foreign_key: :current_version_id

    has_many :versions, ContractVersion

    timestamps(type: :utc_datetime)
  end

  def create_changeset(contract, attrs) do
    contract
    |> cast(attrs, [:name])
    |> update_change(:name, &String.trim/1)
    |> validate_required([:name])
    |> validate_length(:name, min: 3, max: 180)
  end

  def repository_changeset(contract, attrs) do
    contract
    |> change(attrs)
    |> validate_required([:name, :status, :current_version_id])
    |> check_constraint(:status, name: :contracts_status_must_be_valid)
    |> foreign_key_constraint(:current_version_id,
      name: :contracts_current_version_same_contract_fkey
    )
  end

  def status_changeset(contract, attrs) do
    contract
    |> cast(attrs, [:status])
    |> validate_required([:status])
    |> check_constraint(:status, name: :contracts_status_must_be_valid)
  end

  def current_version_changeset(contract, version_id) do
    contract
    |> change(current_version_id: version_id)
    |> foreign_key_constraint(:current_version_id,
      name: :contracts_current_version_same_contract_fkey
    )
  end
end

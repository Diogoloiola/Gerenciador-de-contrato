defmodule ContractManager.Contracts.ContractVersion do
  use Ecto.Schema
  import Ecto.Changeset

  alias ContractManager.Accounts.User
  alias ContractManager.Contracts.{Contract, ContractBlob}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "contract_versions" do
    field :version_number, :integer
    field :message, :string
    field :content, :binary, virtual: true, redact: true
    field :content_hash, :string
    field :version_hash, :string
    field :metadata, :map, default: %{}

    belongs_to :contract, Contract

    belongs_to :blob, ContractBlob,
      define_field: false,
      foreign_key: :content_hash,
      references: :hash,
      type: :string

    belongs_to :parent_version, __MODULE__
    has_many :child_versions, __MODULE__, foreign_key: :parent_version_id
    belongs_to :author, User

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def commit_changeset(version, attrs) do
    version
    |> change(attrs)
    |> validate_required([
      :contract_id,
      :version_number,
      :author_id,
      :content_hash,
      :version_hash,
      :metadata,
      :inserted_at
    ])
    |> validate_number(:version_number, greater_than: 0)
    |> validate_length(:message, max: 500)
    |> validate_length(:content_hash, is: 64)
    |> validate_length(:version_hash, is: 64)
    |> unique_constraint([:contract_id, :version_number])
    |> unique_constraint(:version_hash)
    |> foreign_key_constraint(:contract_id)
    |> foreign_key_constraint(:author_id)
    |> foreign_key_constraint(:content_hash)
    |> foreign_key_constraint(:parent_version_id,
      name: :contract_versions_parent_same_contract_fkey
    )
    |> check_constraint(:version_number,
      name: :contract_versions_number_must_be_positive
    )
    |> check_constraint(:parent_version_id,
      name: :contract_versions_parent_matches_number
    )
  end
end

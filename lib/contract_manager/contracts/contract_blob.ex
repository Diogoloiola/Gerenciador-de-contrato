defmodule ContractManager.Contracts.ContractBlob do
  use Ecto.Schema
  import Ecto.Changeset

  alias ContractManager.Contracts.Hasher

  @primary_key {:hash, :string, autogenerate: false}
  @derive {Inspect, except: [:data]}

  schema "contract_blobs" do
    field :data, :binary, redact: true
    field :byte_size, :integer
    field :compressed_size, :integer

    timestamps(type: :utc_datetime, updated_at: false)
  end

  def build(document) when is_map(document) do
    payload = Hasher.canonical_json(document)
    compressed = :zlib.compress(payload)

    %__MODULE__{}
    |> change(%{
      hash: Hasher.object_hash("blob", payload),
      data: compressed,
      byte_size: byte_size(payload),
      compressed_size: byte_size(compressed)
    })
    |> validate_required([:hash, :data, :byte_size, :compressed_size])
    |> validate_length(:hash, is: 64)
    |> validate_number(:byte_size, greater_than: 0)
    |> validate_number(:compressed_size, greater_than: 0)
    |> unique_constraint(:hash)
    |> check_constraint(:hash, name: :contract_blobs_hash_must_be_sha256)
    |> check_constraint(:byte_size, name: :contract_blobs_sizes_must_be_positive)
  end

  def document!(%__MODULE__{data: data}) when is_binary(data) do
    data
    |> :zlib.uncompress()
    |> Jason.decode!()
  end
end

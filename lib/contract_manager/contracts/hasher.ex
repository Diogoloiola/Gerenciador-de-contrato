defmodule ContractManager.Contracts.Hasher do
  @moduledoc false

  def content_hash(content) do
    content
    |> canonical_json()
    |> then(&object_hash("blob", &1))
  end

  def version_hash(attrs) when is_map(attrs) do
    attrs
    |> Map.take([
      :hash_schema,
      :contract_id,
      :version_number,
      :parent_version_hash,
      :content_hash,
      :author_id,
      :inserted_at,
      :message,
      :metadata
    ])
    |> canonical_json()
    |> then(&object_hash("commit", &1))
  end

  def object_hash(type, payload) when is_binary(type) and is_binary(payload) do
    header = [type, " ", Integer.to_string(byte_size(payload)), <<0>>]

    :crypto.hash(:sha256, [header, payload])
    |> Base.encode16(case: :lower)
  end

  def hash(value) do
    value
    |> canonical_json()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  def canonical_json(value) do
    value
    |> ordered()
    |> Jason.encode!()
  end

  defp ordered(map) when is_map(map) and not is_struct(map) do
    map
    |> Enum.map(fn {key, value} -> {to_string(key), ordered(value)} end)
    |> Enum.sort_by(&elem(&1, 0))
    |> Jason.OrderedObject.new()
  end

  defp ordered(list) when is_list(list), do: Enum.map(list, &ordered/1)
  defp ordered(%DateTime{} = datetime), do: DateTime.to_iso8601(datetime)
  defp ordered(value), do: value
end

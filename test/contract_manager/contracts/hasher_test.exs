defmodule ContractManager.Contracts.HasherTest do
  use ExUnit.Case, async: true

  alias ContractManager.Contracts.Hasher

  test "canonical hashes do not depend on map insertion order" do
    assert Hasher.hash(%{"b" => 2, "a" => 1}) == Hasher.hash(%{"a" => 1, "b" => 2})
  end

  test "content and parent changes produce different hashes" do
    refute Hasher.content_hash(%{"text" => "A"}) == Hasher.content_hash(%{"text" => "B"})

    base = %{
      hash_schema: 1,
      contract_id: Ecto.UUID.generate(),
      version_number: 2,
      parent_version_hash: "a",
      content_hash: "b",
      author_id: Ecto.UUID.generate(),
      inserted_at: ~U[2026-11-28 12:00:00Z],
      message: "Mensagem",
      metadata: %{}
    }

    refute Hasher.version_hash(base) == Hasher.version_hash(%{base | parent_version_hash: "c"})
  end
end

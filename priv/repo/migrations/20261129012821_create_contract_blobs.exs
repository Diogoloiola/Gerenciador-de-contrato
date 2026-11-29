defmodule ContractManager.Repo.Migrations.CreateContractBlobs do
  use Ecto.Migration

  def change do
    create table(:contract_blobs, primary_key: false) do
      add :hash, :string, size: 64, primary_key: true
      add :data, :binary, null: false
      add :byte_size, :bigint, null: false
      add :compressed_size, :bigint, null: false

      timestamps(type: :utc_datetime, updated_at: false)
    end

    create constraint(:contract_blobs, :contract_blobs_hash_must_be_sha256,
             check: "char_length(hash) = 64"
           )

    create constraint(:contract_blobs, :contract_blobs_sizes_must_be_positive,
             check: "byte_size > 0 AND compressed_size > 0"
           )

    alter table(:contract_versions) do
      remove :content, :map, null: false
      remove :plain_text, :text, null: false
    end

    alter table(:contract_versions) do
      modify :content_hash,
             references(:contract_blobs,
               column: :hash,
               type: :string,
               on_delete: :restrict
             ),
             from: :string
    end

    execute(
      """
      CREATE FUNCTION prevent_contract_blob_mutation()
      RETURNS trigger AS $$
      BEGIN
        RAISE EXCEPTION 'contract blobs are immutable';
      END;
      $$ LANGUAGE plpgsql
      """,
      "DROP FUNCTION prevent_contract_blob_mutation()"
    )

    execute(
      """
      CREATE TRIGGER contract_blobs_are_immutable
      BEFORE UPDATE OR DELETE ON contract_blobs
      FOR EACH ROW EXECUTE FUNCTION prevent_contract_blob_mutation()
      """,
      "DROP TRIGGER contract_blobs_are_immutable ON contract_blobs"
    )
  end
end

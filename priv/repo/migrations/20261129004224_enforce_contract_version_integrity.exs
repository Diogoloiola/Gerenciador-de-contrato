defmodule ContractManager.Repo.Migrations.EnforceContractVersionIntegrity do
  use Ecto.Migration

  def up do
    execute """
    ALTER TABLE contract_versions
    ADD CONSTRAINT contract_versions_parent_same_contract_fkey
    FOREIGN KEY (parent_version_id, contract_id)
    REFERENCES contract_versions (id, contract_id)
    ON DELETE RESTRICT
    """

    execute """
    ALTER TABLE contracts
    ADD CONSTRAINT contracts_current_version_same_contract_fkey
    FOREIGN KEY (current_version_id, id)
    REFERENCES contract_versions (id, contract_id)
    ON DELETE RESTRICT
    DEFERRABLE INITIALLY DEFERRED
    """

    execute """
    CREATE FUNCTION prevent_contract_version_mutation()
    RETURNS trigger AS $$
    BEGIN
      RAISE EXCEPTION 'contract versions are immutable';
    END;
    $$ LANGUAGE plpgsql
    """

    execute """
    CREATE TRIGGER contract_versions_are_immutable
    BEFORE UPDATE OR DELETE ON contract_versions
    FOR EACH ROW EXECUTE FUNCTION prevent_contract_version_mutation()
    """
  end

  def down do
    execute "DROP TRIGGER contract_versions_are_immutable ON contract_versions"
    execute "DROP FUNCTION prevent_contract_version_mutation()"

    execute """
    ALTER TABLE contracts
    DROP CONSTRAINT contracts_current_version_same_contract_fkey
    """

    execute """
    ALTER TABLE contract_versions
    DROP CONSTRAINT contract_versions_parent_same_contract_fkey
    """
  end
end

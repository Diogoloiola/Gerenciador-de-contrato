defmodule ContractManager.Repo do
  use Ecto.Repo,
    otp_app: :contract_manager,
    adapter: Ecto.Adapters.Postgres
end

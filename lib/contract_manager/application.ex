defmodule ContractManager.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      ContractManagerWeb.Telemetry,
      ContractManager.Repo,
      {DNSCluster, query: Application.get_env(:contract_manager, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: ContractManager.PubSub},
      ChromicPDF,
      # Start a worker by calling: ContractManager.Worker.start_link(arg)
      # {ContractManager.Worker, arg},
      # Start to serve requests, typically the last entry
      ContractManagerWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: ContractManager.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    ContractManagerWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end

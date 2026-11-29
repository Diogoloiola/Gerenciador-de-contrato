defmodule ContractManager.Contracts.Policy do
  alias ContractManager.Accounts.Scope

  @read_actions [:index, :show, :history, :compare]
  @write_actions [:create, :edit, :restore]

  def authorize(%Scope{user: %{role: role}}, action)
      when action in @read_actions and role in [:viewer, :editor, :admin],
      do: :ok

  def authorize(%Scope{user: %{role: role}}, action)
      when action in @write_actions and role in [:editor, :admin],
      do: :ok

  def authorize(%Scope{user: %{role: :admin}}, :change_status), do: :ok
  def authorize(_, _), do: {:error, :unauthorized}

  def allowed?(scope, action), do: authorize(scope, action) == :ok
end

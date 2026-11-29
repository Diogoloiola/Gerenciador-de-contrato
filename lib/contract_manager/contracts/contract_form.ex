defmodule ContractManager.Contracts.ContractForm do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key false
  embedded_schema do
    field :name, :string
    field :content, :string
    field :message, :string
    field :base_version_id, :binary_id
  end

  def create_changeset(form, attrs \\ %{}) do
    form
    |> cast(attrs, [:name, :content, :message])
    |> update_change(:name, &String.trim/1)
    |> update_change(:message, &String.trim/1)
    |> validate_required([:name, :content])
    |> validate_length(:name, min: 3, max: 180)
    |> validate_length(:message, max: 500)
  end

  def edit_changeset(form, attrs \\ %{}) do
    form
    |> cast(attrs, [:content, :message, :base_version_id])
    |> update_change(:message, &String.trim/1)
    |> validate_required([:content, :base_version_id])
    |> validate_length(:message, max: 500)
  end
end

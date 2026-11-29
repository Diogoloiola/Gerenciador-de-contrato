# Script for populating the database. You can run it as:
#
#     mix run priv/repo/seeds.exs
#
# Inside the script, you can read and write to any of your
# repositories directly:
#
#     ContractManager.Repo.insert!(%ContractManager.SomeSchema{})
#
# We recommend using the bang functions (`insert!`, `update!`
# and so on) as they will fail if something goes wrong.

if Mix.env() != :test do
  alias ContractManager.Accounts.User
  alias ContractManager.Repo

  email = System.get_env("SEED_USER_EMAIL", "admin@contractmanager.local")
  password = System.get_env("SEED_USER_PASSWORD", "ChangeMe123456!")

  case Repo.get_by(User, email: email) do
    nil ->
      %User{}
      |> User.email_changeset(%{email: email})
      |> User.password_changeset(%{password: password})
      |> User.role_changeset(%{role: :admin})
      |> Ecto.Changeset.put_change(:confirmed_at, DateTime.utc_now(:second))
      |> Repo.insert!()

      IO.puts("Created seed user: #{email}")

    _user ->
      IO.puts("Seed user already exists: #{email}")
  end
end

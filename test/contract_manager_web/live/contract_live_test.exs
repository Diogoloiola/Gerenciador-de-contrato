defmodule ContractManagerWeb.ContractLiveTest do
  use ContractManagerWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import ContractManager.ContractsFixtures

  alias ContractManager.Contracts

  setup :register_and_log_in_user

  test "lists contracts and exposes the creation action", %{conn: conn, user: user} do
    contract = contract_fixture(user)
    {:ok, view, _html} = live(conn, ~p"/contracts")

    assert has_element?(view, "#contracts-index")
    assert has_element?(view, "#new-contract-button")
    assert has_element?(view, "#show-contract-#{contract.id}")
  end

  test "creates the initial version from the rich text form", %{conn: conn} do
    {:ok, view, _html} = live(conn, ~p"/contracts/new")
    assert has_element?(view, "#contract-rich-editor[phx-hook='ContractEditor']")

    params = %{
      "name" => "Contrato LiveView",
      "content" => Jason.encode!(document("Conteúdo inicial")),
      "message" => "Versão inicial"
    }

    render_submit(view, "save", %{"contract_form" => params})

    assert_redirect(view)
  end

  test "renders current snapshot and history", %{conn: conn, user: user} do
    contract = contract_fixture(user)

    {:ok, show, _html} = live(conn, ~p"/contracts/#{contract.id}")
    assert has_element?(show, "#contract-show")
    assert has_element?(show, "#current-version-metadata")
    assert has_element?(show, "#edit-contract-button")

    {:ok, history, _html} = live(conn, ~p"/contracts/#{contract.id}/history")
    assert has_element?(history, "#contract-history")
    assert has_element?(history, "#show-version-#{contract.current_version.id}")
  end

  test "compares non-consecutive snapshots and toggles split mode", %{
    conn: conn,
    user: user,
    scope: scope
  } do
    contract = contract_fixture(user)
    first = contract.current_version

    {:ok, second} =
      Contracts.create_version(scope, contract.id, %{
        base_version_id: first.id,
        content: document("O prazo é de 60 dias."),
        message: "Novo prazo"
      })

    {:ok, view, _html} =
      live(conn, ~p"/contracts/#{contract.id}/compare?from=#{first.id}&to=#{second.id}")

    render_async(view, 1_000)
    assert has_element?(view, "#comparison-results")
    assert has_element?(view, "#unified-diff")

    view |> element("#split-mode-button") |> render_click()
    assert has_element?(view, "#split-diff")
  end

  test "viewer does not see write actions", %{user: user} do
    user =
      user
      |> Ecto.Changeset.change(role: :viewer)
      |> ContractManager.Repo.update!()

    conn = log_in_user(Phoenix.ConnTest.build_conn(), user)
    {:ok, view, _html} = live(conn, ~p"/contracts")
    refute has_element?(view, "#new-contract-button")
  end
end

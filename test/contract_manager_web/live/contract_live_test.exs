defmodule ContractManagerWeb.ContractLiveTest do
  use ContractManagerWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import ContractManager.ContractsFixtures

  alias ContractManager.Contracts
  alias ContractManager.Contracts.{Contract, ContractVersion}
  alias ContractManager.Repo

  setup :register_and_log_in_user

  test "lists contracts and exposes the creation action", %{conn: conn, user: user} do
    contract = contract_fixture(user)
    {:ok, view, _html} = live(conn, ~p"/contracts")

    assert has_element?(view, "#contracts-index")
    assert has_element?(view, "#new-contract-button")
    assert has_element?(view, "#show-contract-#{contract.id}")
  end

  test "creates the initial version and persists the uploaded DOCX", %{
    conn: conn,
    scope: scope
  } do
    {:ok, view, _html} = live(conn, ~p"/contracts/new")
    assert has_element?(view, "#docx-editor[phx-hook='DocxEditorHook']")

    assert has_element?(
             view,
             "#contract-metadata-form input[type='file'][name='docx'][data-phx-auto-upload]"
           )

    bytes = document("Conteúdo inicial que deve ser persistido")

    view
    |> form("#contract-metadata-form", %{
      "contract_form" => %{
        "name" => "Contrato LiveView",
        "message" => "Versão inicial"
      }
    })
    |> render_change()

    render_hook(view, "docx_ready")
    render_click(view, "request_save", %{})
    assert_push_event(view, "docx:request-save", %{})

    upload =
      file_input(view, "#contract-metadata-form", :docx, [
        %{
          name: "contrato.docx",
          content: bytes,
          type: "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        }
      ])

    render_upload(upload, "contrato.docx")

    assert Repo.aggregate(Contract, :count) == 1
    assert Repo.aggregate(ContractVersion, :count) == 1

    assert {:ok, [%{id: contract_id}]} = Contracts.list_contracts(scope)
    assert {:ok, saved_contract} = Contracts.fetch_contract(scope, contract_id)
    assert saved_contract.name == "Contrato LiveView"
    assert saved_contract.current_version.content == bytes
    assert saved_contract.current_version.message == "Versão inicial"
    assert saved_contract.current_version.metadata["filename"] == "contrato.docx"
  end

  test "creates a new version and persists the edited DOCX", %{
    conn: conn,
    user: user,
    scope: scope
  } do
    contract = contract_fixture(user)
    initial_version = contract.current_version
    edited_bytes = document("Conteúdo alterado e persistido na segunda versão")

    {:ok, view, _html} = live(conn, ~p"/contracts/#{contract.id}/edit")

    view
    |> form("#contract-metadata-form", %{
      "contract_form" => %{
        "base_version_id" => initial_version.id,
        "message" => "Documento atualizado"
      }
    })
    |> render_change()

    render_hook(view, "docx_ready")
    render_click(view, "request_save", %{})
    assert_push_event(view, "docx:request-save", %{})

    upload =
      file_input(view, "#contract-metadata-form", :docx, [
        %{
          name: "contrato-editado.docx",
          content: edited_bytes,
          type: "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
        }
      ])

    render_upload(upload, "contrato-editado.docx")

    assert Repo.aggregate(ContractVersion, :count) == 2
    assert {:ok, saved_contract} = Contracts.fetch_contract(scope, contract.id)
    assert saved_contract.current_version.version_number == 2
    assert saved_contract.current_version.parent_version_id == initial_version.id
    assert saved_contract.current_version.content == edited_bytes
    assert saved_contract.current_version.message == "Documento atualizado"
    assert saved_contract.current_version.metadata["filename"] == "contrato-editado.docx"
  end

  test "renders current snapshot and history", %{conn: conn, user: user} do
    contract = contract_fixture(user)

    {:ok, show, _html} = live(conn, ~p"/contracts/#{contract.id}")
    assert has_element?(show, "#contract-show")
    assert has_element?(show, "#current-version-metadata")
    assert has_element?(show, "#current-version-message")
    assert has_element?(show, "#edit-contract-button")
    refute has_element?(show, ".contract-document")

    {:ok, history, _html} = live(conn, ~p"/contracts/#{contract.id}/history")
    assert has_element?(history, "#contract-history")
    assert has_element?(history, "#show-version-#{contract.current_version.id}")

    {:ok, version_show, _html} =
      live(conn, ~p"/contracts/#{contract.id}/versions/#{contract.current_version.id}")

    assert has_element?(version_show, "#version-message")
    refute has_element?(version_show, ".contract-document")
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

defmodule ContractManagerWeb.DocumentControllerTest do
  use ContractManagerWeb.ConnCase, async: true

  import ContractManager.ContractsFixtures

  setup :register_and_log_in_user

  test "downloads an authenticated contract version as DOCX", %{conn: conn, user: user} do
    contract = contract_fixture(user)
    version = contract.current_version

    conn =
      conn
      |> put_req_header("accept", "*/*")
      |> get(~p"/contracts/#{contract.id}/versions/#{version.id}/document")

    assert response(conn, 200) == version.content

    assert get_resp_header(conn, "content-type") == [
             "application/vnd.openxmlformats-officedocument.wordprocessingml.document"
           ]

    assert get_resp_header(conn, "content-disposition") |> List.first() =~ ".docx"
  end

  test "redirects unauthenticated downloads to login", %{user: user} do
    contract = contract_fixture(user)
    version = contract.current_version

    conn =
      build_conn()
      |> get(~p"/contracts/#{contract.id}/versions/#{version.id}/document")

    assert redirected_to(conn) == ~p"/users/log-in"
  end
end

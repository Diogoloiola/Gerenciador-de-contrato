defmodule ContractManagerWeb.PageControllerTest do
  use ContractManagerWeb.ConnCase

  test "GET /", %{conn: conn} do
    conn = get(conn, ~p"/")
    assert html_response(conn, 200) =~ "Um histórico completo para cada contrato"
  end
end

defmodule ContractManagerWeb.PageController do
  use ContractManagerWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end

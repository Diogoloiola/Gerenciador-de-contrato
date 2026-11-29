defmodule ContractManagerWeb.DocumentController do
  use ContractManagerWeb, :controller

  alias ContractManager.Contracts

  @docx_content_type "application/vnd.openxmlformats-officedocument.wordprocessingml.document"

  def show(conn, %{"contract_id" => contract_id, "version_id" => version_id}) do
    case Contracts.fetch_version(conn.assigns.current_scope, contract_id, version_id) do
      {:ok, version} ->
        send_download(conn, {:binary, version.content},
          filename: filename(version),
          content_type: @docx_content_type
        )

      {:error, :unauthorized} ->
        send_resp(conn, :forbidden, "Acesso negado")

      _error ->
        send_resp(conn, :not_found, "Documento não encontrado")
    end
  end

  defp filename(version) do
    version.metadata
    |> Map.get("filename", "contrato-v#{version.version_number}.docx")
    |> Path.basename()
    |> ensure_docx_extension()
  end

  defp ensure_docx_extension(filename) do
    if String.downcase(Path.extname(filename)) == ".docx",
      do: filename,
      else: "#{filename}.docx"
  end
end

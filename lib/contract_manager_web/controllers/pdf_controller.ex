defmodule ContractManagerWeb.PdfController do
  use ContractManagerWeb, :controller

  alias ContractManager.Contracts

  @max_html_bytes 25_000_000
  @content_security_policy "default-src 'none'; img-src data:; style-src 'unsafe-inline'; font-src data:"

  def create(conn, %{"contract_id" => contract_id}) do
    with true <- Contracts.allowed?(conn.assigns.current_scope, :edit),
         {:ok, contract} <- Contracts.fetch_contract(conn.assigns.current_scope, contract_id),
         {:ok, html, conn} <- read_html(conn),
         :ok <- validate_html(html),
         {:ok, encoded_pdf} <- render_pdf(secure_html(html)),
         {:ok, pdf} <- Base.decode64(encoded_pdf) do
      send_download(conn, {:binary, pdf},
        filename: pdf_filename(contract.name),
        content_type: "application/pdf"
      )
    else
      false ->
        send_resp(conn, :forbidden, "Acesso negado")

      {:error, :too_large, conn} ->
        send_resp(conn, :request_entity_too_large, "Documento muito grande")

      {:error, :invalid_html, conn} ->
        send_resp(conn, :unprocessable_entity, "Documento inválido")

      {:error, :invalid_html} ->
        send_resp(conn, :unprocessable_entity, "Documento inválido")

      {:error, :not_found} ->
        send_resp(conn, :not_found, "Contrato não encontrado")

      {:error, _reason} ->
        send_resp(conn, :internal_server_error, "Não foi possível gerar o PDF")

      :error ->
        send_resp(conn, :internal_server_error, "PDF inválido")
    end
  end

  defp read_html(conn), do: read_html(conn, [], 0)

  defp read_html(conn, chunks, size) do
    case Plug.Conn.read_body(conn, length: @max_html_bytes, read_length: 1_000_000) do
      {:ok, chunk, conn} when size + byte_size(chunk) <= @max_html_bytes ->
        {:ok, IO.iodata_to_binary(Enum.reverse([chunk | chunks])), conn}

      {:ok, _chunk, conn} ->
        {:error, :too_large, conn}

      {:more, chunk, conn} when size + byte_size(chunk) < @max_html_bytes ->
        read_html(conn, [chunk | chunks], size + byte_size(chunk))

      {:more, _chunk, conn} ->
        {:error, :too_large, conn}

      {:error, _reason} ->
        {:error, :invalid_html, conn}
    end
  end

  defp validate_html(html) do
    if byte_size(html) > 0 and byte_size(html) <= @max_html_bytes and
         String.contains?(html, "<head>") and
         String.contains?(html, "<meta name=\"contract-manager-pdf\"") do
      :ok
    else
      {:error, :invalid_html}
    end
  end

  defp secure_html(html) do
    policy = ~s(<meta http-equiv="Content-Security-Policy" content="#{@content_security_policy}">)
    String.replace(html, "<head>", "<head>#{policy}", global: false)
  end

  defp render_pdf(html) do
    ChromicPDF.print_to_pdf({:html, html},
      print_to_pdf: %{printBackground: true, preferCSSPageSize: true}
    )
  rescue
    _error -> {:error, :render_failed}
  end

  defp pdf_filename(name) do
    name
    |> String.replace(~r/[^[:alnum:]_-]+/u, "-")
    |> String.trim("-")
    |> case do
      "" -> "documento.pdf"
      basename -> "#{basename}.pdf"
    end
  end
end

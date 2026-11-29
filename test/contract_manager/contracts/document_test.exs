defmodule ContractManager.Contracts.DocumentTest do
  use ExUnit.Case, async: true

  alias ContractManager.Contracts.Document

  test "preserves supported rich text structure" do
    content = %{
      "type" => "doc",
      "content" => [
        %{
          "type" => "heading",
          "attrs" => %{"level" => 2, "textAlign" => "center", "onclick" => "evil()"},
          "content" => [
            %{"type" => "text", "text" => "Cláusula", "marks" => [%{"type" => "bold"}]}
          ]
        }
      ]
    }

    assert {:ok, normalized} = Document.normalize(content)
    heading = normalized["content"] |> List.first()
    assert heading["attrs"] == %{"level" => 2, "textAlign" => "center"}
    assert Document.plain_text(normalized) == "Cláusula"
  end

  test "rejects unsafe links" do
    content = %{
      "type" => "doc",
      "content" => [
        %{
          "type" => "paragraph",
          "content" => [
            %{
              "type" => "text",
              "text" => "Clique",
              "marks" => [%{"type" => "link", "attrs" => %{"href" => "javascript:alert(1)"}}]
            }
          ]
        }
      ]
    }

    assert {:error, :unsafe_link} = Document.normalize(content)
  end

  test "rejects unsupported nodes instead of rendering arbitrary HTML" do
    assert {:error, :unsupported_document_node} =
             Document.normalize(%{"type" => "doc", "content" => [%{"type" => "script"}]})
  end
end

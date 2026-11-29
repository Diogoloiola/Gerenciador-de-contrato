---
name: ecto-readable-functions
description: Cria e refatora código Elixir com Ecto e Ecto.Multi em funções privadas pequenas, mantendo funções orquestradoras legíveis e evitando lógica extensa inline em pipelines e callbacks.
---

# Ecto Readable Functions

Use esta skill sempre que criar ou refatorar código que utilize Ecto, especialmente `Ecto.Multi`, `Repo.transaction/1`, consultas `from/2`, operações de persistência ou callbacks de transação.

## Objetivo

O código Ecto deve deixar clara a intenção da operação antes dos detalhes de implementação.

A função principal deve funcionar como um orquestrador e mostrar apenas as etapas relevantes do fluxo. Detalhes de consulta, validação, transformação, cálculo e persistência devem ficar em funções privadas pequenas e nomeadas.

## Regras obrigatórias

1. Não coloque lógica de negócio extensa diretamente dentro de `Multi.run/3`, `Multi.update/3`, `Multi.insert/3`, `Multi.delete/3` ou callbacks equivalentes.
2. Cada etapa de um `Ecto.Multi` deve ser adicionada por uma função privada com nome semântico, como `add_product_step/2`, `add_stock_step/2` ou `add_movement_step/2`.
3. O callback de uma etapa deve delegar a lógica para outra função privada quando houver consulta, cálculo, validação, transformação ou branching.
4. A função que monta a transação deve ser curta e apresentar apenas a sequência das etapas.
5. A função que executa `Repo.transaction/1` deve ficar separada da montagem do `Multi` quando isso melhorar a leitura.
6. Normalize dados de entrada antes de montar o `Multi`.
7. Mantenha dependências entre etapas explícitas pelo mapa `changes` do `Ecto.Multi`.
8. Preserve os nomes das etapas e os erros retornados, salvo quando a tarefa pedir alteração de comportamento.
9. Evite `case`, `if`, `with` ou consultas Ecto longas dentro do pipeline principal.
10. Prefira funções pequenas com uma única responsabilidade.
11. Quando uma consulta Ecto tiver lógica relevante, extraia-a para uma função dedicada. Se houver associação definida no schema, prefira consultar por associações com `assoc/2` em vez de reproduzir relacionamentos manualmente.
12. Não misture montagem de query, execução de query, regra de negócio e montagem de changeset na mesma função se elas puderem ser separadas com nomes claros.
13. Não altere testes existentes apenas para adaptar a refatoração. Preserve o comportamento esperado, salvo instrução explícita em contrário.

## Estrutura preferida para Ecto.Multi

Prefira esta forma:

```elixir
defp transact(attrs) do
  attrs
  |> normalize_operation()
  |> build_transaction()
  |> Repo.transaction()
  |> handle_transaction_result()
end


defp build_transaction(operation) do
  Multi.new()
  |> add_first_step(operation)
  |> add_second_step(operation)
  |> add_third_step(operation)
end


defp add_first_step(multi, operation) do
  Multi.run(multi, :first_step, fn repo, changes ->
    execute_first_step(repo, changes, operation)
  end)
end
```

Evite esta forma:

```elixir
Multi.new()
|> Multi.run(:first_step, fn repo, _changes ->
  query =
    from item in Item,
      where: item.id == ^id

  case repo.one(query) do
    nil -> {:error, :not_found}
    item -> {:ok, item}
  end
end)
|> Multi.run(:second_step, fn repo, changes ->
  # mais lógica inline
end)
```

## Consultas Ecto

Uma função de regra não deve precisar conhecer todos os detalhes da query quando esses detalhes puderem ser nomeados.

Prefira:

```elixir
defp fetch_product(repo, product_id, company_id) do
  product_id
  |> product_by_company_query(company_id)
  |> repo.one()
  |> case do
    nil -> {:error, :product_not_found}
    product -> {:ok, product}
  end
end


defp product_by_company_query(product_id, company_id) do
  from product in Product,
    where: product.id == ^product_id,
    where: product.company_id == ^company_id
end
```

Se a query for muito simples e usada uma única vez, ela pode permanecer na função de execução, desde que a função continue curta e tenha uma única responsabilidade.

## Cálculos e validações

Não faça cálculos relevantes dentro do callback do `Multi.run`.

Prefira:

```elixir
defp add_new_quantity_step(multi, operation) do
  Multi.run(multi, :new_quantity, fn repo, changes ->
    calculate_new_quantity(repo, changes, operation)
  end)
end


defp calculate_new_quantity(_repo, %{stock: stock}, %{quantity: quantity}) do
  new_quantity = Decimal.add(stock.current_quantity, quantity)

  if Decimal.negative?(new_quantity) do
    {:error, :insufficient_stock}
  else
    {:ok, new_quantity}
  end
end
```

## Operações dependentes de etapas anteriores

Ao usar resultados de etapas anteriores, faça pattern matching apenas nos dados necessários:

```elixir
defp create_movement(repo, %{batch: batch, supplier: supplier}, operation) do
  # implementação
end
```

Evite receber o mapa inteiro e acessar várias chaves espalhadas pela função quando elas podem aparecer diretamente na assinatura.

## Resultado da transação

Prefira encapsular o tratamento do resultado:

```elixir
defp handle_transaction_result({:ok, %{movement: movement}}), do: {:ok, movement}

defp handle_transaction_result({:error, _step, reason, _changes}), do: {:error, reason}
```

## Checklist antes de finalizar

- A função principal mostra o fluxo sem esconder intenção em callbacks grandes?
- Cada etapa do `Ecto.Multi` possui uma função privada semanticamente nomeada?
- Callbacks do `Multi` estão pequenos?
- Queries relevantes estão isoladas?
- Cálculos e validações estão fora do pipeline principal?
- Dependências entre etapas estão explícitas no `changes`?
- Os erros e a ordem transacional foram preservados?
- A refatoração reduziu complexidade sem criar funções artificiais ou genéricas demais?
- O código segue o padrão estrutural já existente na aplicação?

## Prioridade

As instruções explícitas do usuário têm prioridade sobre esta skill. Use estas regras como padrão quando o usuário não solicitar uma estrutura diferente.
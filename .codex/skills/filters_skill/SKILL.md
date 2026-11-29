# Regras para criar filtros em aplicações Phoenix

Use estas regras ao criar ou editar filtros de listagem com Ecto. Adapte o namespace, o schema, os campos e os valores permitidos ao domínio da aplicação. O exemplo usa sessões de caixa e PostgreSQL.

## Regras obrigatórias

### 1. Criar um módulo de filtros por recurso

Use o nome `<Namespace>.<Recurso>.Filters`. Declare um `alias` por linha, com o caminho completo de cada módulo. Mantenha a construção da consulta no módulo de filtros e a execução no contexto.

### 2. Receber a consulta base e os parâmetros em `filter/2`

Use o schema como consulta padrão e `%{}` como parâmetros padrão. Aceite também uma consulta já construída pelo contexto, por exemplo, com o escopo da empresa aplicado. Cada filtro deve acrescentar condições a essa consulta. Retorne a consulta para que o chamador possa ordenar, paginar ou executar o resultado.

### 3. Declarar as chaves permitidas em `@permitted_filters`

Liste as chaves como strings. Aceite chaves string ou átomo e normalize-as para string antes de chamar `filter_by/3`. Ignore chaves desconhecidas, valores nulos e textos vazios ou compostos apenas por espaços. Preserve valores como `false` e `0` quando fizerem sentido para o filtro.

### 4. Aplicar os filtros com `Enum.reduce/3`

Use a consulta base como acumulador e passe a consulta acumulada a cada chamada de `filter_by(chave, valor, query)`. Dois filtros preenchidos devem restringir o mesmo resultado. Por exemplo, ao buscar “Ana” e selecionar “aberto”, a listagem deve trazer somente sessões abertas que correspondam à busca.

### 5. Usar pattern matching por filtro e validar os valores

Crie cláusulas pequenas de `filter_by/3`. Para campos enumerados, declare os valores aceitos explicitamente. Para identificadores recebidos do formulário, valide o valor conforme o tipo do campo no schema. Neste modelo de listagem, um valor inválido devolve a consulta acumulada. O escopo de acesso deve vir do contexto, independentemente dos filtros opcionais.

### 6. Agrupar as alternativas da busca textual

As alternativas de um mesmo campo de busca devem formar uma única condição na consulta principal. No exemplo, uma sessão corresponde à busca quando o nome ou o e-mail do operador corresponde ao texto, ou quando o ID da sessão contém esse texto.

Use `or_where/3` dentro de uma consulta auxiliar e aplique o conjunto de IDs correspondentes com `where/3` na consulta principal. Assim, a busca continua respeitando o status, a empresa e quaisquer restrições que o chamador já tenha aplicado. Interpole valores com `^`. A busca abaixo usa os curingas de `ILIKE` do PostgreSQL, inclusive quando o usuário digita `%` ou `_`.

### 7. Seguir o estilo Elixir do projeto

Escreva funções e condicionais em blocos. Prefira funções pequenas, pattern matching e pipelines legíveis. Use `&&` e `||` em expressões Elixir comuns. Dentro das consultas Ecto, componha predicados com `where` e `or_where`, conforme o exemplo.

## Exemplo completo

```elixir
defmodule Example.CashRegisters.Filters do
  import Ecto.Query, warn: false

  alias Example.Accounts.User
  alias Example.CashRegisters.CashRegisterSession

  @permitted_filters ["search", "status", "opened_by_user_id"]

  def filter(query \\ CashRegisterSession, params \\ %{}) do
    params
    |> Enum.filter(&permitted_filter?/1)
    |> Enum.reduce(query, &apply_filter/2)
  end

  defp permitted_filter?({key, value}) when is_atom(key) do
    permitted_filter?({Atom.to_string(key), value})
  end

  defp permitted_filter?({key, value}) do
    key in @permitted_filters && present?(value)
  end

  defp present?(value) when is_binary(value) do
    String.trim(value) != ""
  end

  defp present?(value) do
    !is_nil(value)
  end

  defp apply_filter({key, value}, query) do
    filter_by(to_string(key), value, query)
  end

  def filter_by("search", value, query) when is_binary(value) do
    pattern = "%#{String.trim(value)}%"

    operator_ids =
      User
      |> where([user], ilike(user.name, ^pattern))
      |> or_where([user], ilike(user.email, ^pattern))
      |> select([user], user.id)

    session_ids =
      CashRegisterSession
      |> where([session], session.opened_by_user_id in subquery(operator_ids))
      |> or_where([session], fragment("CAST(? AS TEXT) ILIKE ?", session.id, ^pattern))
      |> select([session], session.id)

    where(query, [session], session.id in subquery(session_ids))
  end

  def filter_by("status", value, query) when value in [:open, "open"] do
    where(query, [session], session.status == :open)
  end

  def filter_by("status", value, query) when value in [:closed, "closed"] do
    where(query, [session], session.status == :closed)
  end

  def filter_by("opened_by_user_id", value, query) do
    CashRegisterSession.__schema__(:type, :opened_by_user_id)
    |> Ecto.Type.cast(value)
    |> filter_by_operator(query)
  end

  def filter_by(_key, _value, query) do
    query
  end

  defp filter_by_operator({:ok, nil}, query) do
    query
  end

  defp filter_by_operator({:ok, operator_id}, query) do
    where(query, [session], session.opened_by_user_id == ^operator_id)
  end

  defp filter_by_operator(:error, query) do
    query
  end
end
```

## Uso no contexto

Passe a consulta do recurso como primeiro argumento. Uma chamada com apenas um argumento interpreta esse argumento como a consulta. Para usar o schema padrão sem filtros, chame `Filters.filter()`.

```elixir
alias Example.CashRegisters.Filters

def list_sessions(scoped_query, params) do
  scoped_query
  |> Filters.filter(params)
  |> Repo.all()
end
```

Por exemplo, `%{"search" => "Ana", "status" => "open"}` aplica os dois critérios. Com `%{"status" => "open", "opened_by_user_id" => ""}`, somente o status restringe o resultado.

## Restrições

- Não introduzir `with`, os operadores Elixir `and` e `or`, funções ou condicionais com `, do:`, ou aliases agrupados com chaves.
- Não converter chaves externas em átomos com `String.to_atom/1`.
- Não executar a consulta em `filter/2` ou `filter_by/3`.
- Não alterar código fora do escopo da tarefa apenas para adequá-lo ao estilo.

## Checklist obrigatório

- [ ] Cada módulo tem seu próprio `alias`, com o caminho completo em linha própria.
- [ ] As chaves aceitas estão em `@permitted_filters`.
- [ ] Parâmetros vazios, desconhecidos ou inválidos preservam a consulta acumulada.
- [ ] Cada filtro trata seus valores com cláusulas pequenas de `filter_by/3`.
- [ ] Dois filtros válidos funcionam juntos em qualquer ordem.
- [ ] Todas as alternativas da busca respeitam o escopo de acesso recebido.
- [ ] O contexto recebe uma consulta Ecto pronta para ordenar, paginar e executar.
- [ ] O código segue as regras de estilo Elixir do projeto.

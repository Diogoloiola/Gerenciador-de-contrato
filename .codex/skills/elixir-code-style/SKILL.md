# Elixir Code Style Rules

Use estas regras obrigatoriamente ao criar, editar ou refatorar código Elixir neste projeto.

## Regras obrigatórias

### 1. Nunca usar `with`

Separe as etapas em funções pequenas. Use cláusulas com pattern matching para continuar em caso de sucesso e propagar erros. Utilize `case` quando necessário.

```elixir
def process_product(id) do
  id
  |> get_product()
  |> process_product_result()
end

defp process_product_result({:ok, product}) do
  get_stock(product)
end

defp process_product_result({:error, reason}) do
  {:error, reason}
end
```

### 2. Não escrever funções inline

Use blocos `do ... end` em todas as definições com implementação, inclusive funções privadas.

```elixir
def active?(user) do
  user.status == :active
end

defp normalize(value) do
  String.trim(value)
end
```

### 3. Não escrever condicionais inline

Use blocos em `if` e `unless`, inclusive quando houver apenas um ramo.

```elixir
if active? do
  save(record)
else
  {:error, :inactive}
end
```

### 4. Não colocar callbacks ou funções anônimas complexas inline

Distribua a lógica por várias linhas. Quando ela crescer, extraia uma função privada com nome claro.

```elixir
Enum.map(users, &user_name/1)

defp user_name(user) do
  if user.active do
    user.name
  else
    nil
  end
end
```

### 5. Usar `&&` e `||`

Use `&&` e `||` nas expressões lógicas. Evite introduzir `and` ou `or`. Em guards que precisariam combinar condições, reorganize as cláusulas com pattern matching ou mova a expressão para o corpo da função.

### 6. Priorizar pattern matching e funções pequenas

Separe validação, criação de registros e notificação em etapas com responsabilidades claras. Trate os resultados em cláusulas distintas. Evite aninhar vários blocos de `case`. Use pipelines quando melhorarem a leitura.

### 7. Declarar um `alias` por linha

Escreva o caminho completo de cada módulo em uma declaração individual, mesmo quando vários módulos compartilham o mesmo prefixo. A proibição de agrupar com chaves também vale para agrupamentos distribuídos em várias linhas.

Evite o agrupamento abaixo.

```elixir
alias Example.Accounts.{User, UserToken, UserNotifier}
alias Example.Accounts.Scope
alias Example.Companies.{Company, UserCompany}
```

Declare os mesmos módulos assim.

```elixir
alias Example.Accounts.User
alias Example.Accounts.UserToken
alias Example.Accounts.UserNotifier
alias Example.Accounts.Scope
alias Example.Companies.Company
alias Example.Companies.UserCompany
```

## Restrições

Revise o código criado ou modificado e corrija as violações introduzidas antes de concluir. Não altere código existente apenas por estilo fora da tarefa, exceto quando necessário para manter a consistência na região modificada.

## Checklist obrigatório

- [ ] Nenhum `with`, `and` ou `or` introduzido como construção da linguagem.
- [ ] Nenhuma função pública ou privada com implementação abreviada usando `, do:`.
- [ ] Nenhum `if` ou `unless` usando `, do:`.
- [ ] Nenhuma condicional, função anônima ou callback complexo em uma única linha.
- [ ] Funções pequenas, com preferência por pattern matching.
- [ ] Pipelines onde melhoram a leitura.
- [ ] Lógica complexa extraída para funções privadas com nomes claros.
- [ ] Nenhum `case` profundamente aninhado.
- [ ] Um módulo por declaração de `alias`, com caminho completo, em linha própria e sem agrupamento por chaves.

# Regras para LiveViews e componentes Phoenix

Use estas regras ao criar, editar ou refatorar LiveViews, LiveComponents e componentes funcionais em qualquer aplicação Phoenix.

## Regras obrigatórias

### 1. Colocar a parte visual primeiro

Em uma LiveView ou LiveComponent que define `render/1`, coloque essa função antes dos callbacks de ciclo de vida e de eventos. Em um componente funcional, coloque `attr` e `slot` imediatamente antes da função que descrevem.

O exemplo mostra a ordem das funções em uma LiveView.

```elixir
@impl true
def render(assigns) do
  ~H"""
  <button type="button" phx-click="toggle" aria-expanded={to_string(@expanded?)}>
    Detalhes
  </button>
  <p :if={@expanded?}>Informações adicionais</p>
  """
end

@impl true
def mount(_params, _session, socket) do
  socket = assign(socket, :expanded?, false)

  {:ok, socket}
end

@impl true
def handle_event("toggle", _params, socket) do
  socket = assign(socket, :expanded?, !socket.assigns.expanded?)

  {:noreply, socket}
end
```

### 2. Dividir componentes grandes por responsabilidade

Quando o template ficar difícil de acompanhar, identifique trechos com uma finalidade própria, como um formulário, uma lista de resultados ou um painel de ações. Extraia esses trechos para uma pasta `components/` próxima à funcionalidade. Nomeie cada componente pelo que ele apresenta ou permite fazer.

Mantenha a composição da página na LiveView. Passe a cada componente os dados de que ele precisa. Ao mover o HEEx, preserve os IDs e o destino dos eventos usados pela tela. Para uma seção que apenas apresenta dados ou encaminha eventos à LiveView, prefira um componente funcional.

### 3. Atribuir o socket antes da tupla de retorno

Quando um callback modificar o socket, atribua o resultado a `socket` e retorne a tupla em uma linha própria. Aplique a mesma convenção aos caminhos de sucesso e erro. Preserve o formato de retorno esperado por cada callback.

```elixir
socket =
  socket
  |> assign(:loading?, false)
  |> assign(:items, items)

{:noreply, socket}
```

### 4. Acessar os dados pelo contrato definido no projeto

Confira no código que produz os dados quais são os campos, tipos e valores opcionais. Para um atributo `item` cujo contrato define o campo `title`, use `@item.title` no HEEx. Para um mapa externo com chaves string, use o caminho documentado por essa integração.

Evite procurar recursivamente por chaves, testar várias grafias por tentativa ou percorrer estruturas diferentes até achar um valor. Se a aplicação aceita múltiplos formatos de entrada, normalize-os no ponto que recebe esses formatos. Preserve valores válidos como `false` e `0` ao tratar dados ausentes.

### 5. Validar no ponto responsável

Valide parâmetros externos ao recebê-los e aplique as permissões ao carregar dados ou executar ações. No componente, trate estados que mudam a apresentação, como uma lista vazia ou um atributo opcional ausente. Evite repetir verificações que o contexto já garante.

### 6. Evitar funções privadas que apenas repassam chamadas

Mantenha operações simples no lugar em que são usadas. Extraia uma função quando ela representar uma decisão identificável, reunir uma transformação complexa ou eliminar repetição relevante. Ter poucas linhas, por si só, não justifica extrair nem manter uma função.

Para arquivos, use diretamente a API do uploader adotado pelo projeto. Se a API recebe o anexo, o registro e a opção de assinatura, a chamada pode ser escrita assim.

```elixir
uploader.url({attachment, record}, signed: signed?)
```

Quando o arquivo for opcional, condicione a exibição do link à presença do anexo. Use as opções de acesso exigidas pelo armazenamento da aplicação.

### 7. Seguir o estilo Elixir do projeto

Declare um `alias` por linha, com o caminho completo do módulo. Escreva funções e condicionais em blocos `do ... end`. Prefira pattern matching e use pipelines quando tornarem a sequência mais clara. Em expressões lógicas comuns, inclusive no HEEx, use `&&` e `||`.

## Restrições

- Não introduzir `with`, os operadores `and` e `or`, aliases agrupados com chaves ou funções e condicionais abreviadas com `, do:`.
- Não criar callbacks de ciclo de vida apenas para reproduzir a estrutura de um exemplo.
- Não criar buscas genéricas de campos quando a estrutura dos dados é conhecida.
- Não alterar módulos fora do escopo da tarefa apenas por estilo.

## Checklist obrigatório

- [ ] A parte visual aparece antes dos callbacks, quando presentes.
- [ ] Seções extraídas têm responsabilidade clara e ficam em `components/`.
- [ ] O callback atribui o socket modificado antes de retorná-lo.
- [ ] Cada acesso a dados corresponde ao contrato real da aplicação.
- [ ] Entradas externas, permissões e estados opcionais são tratados no ponto responsável.
- [ ] Funções auxiliares expressam uma regra ou transformação concreta.
- [ ] Links de arquivos, quando presentes, usam diretamente a API do uploader.
- [ ] O código Elixir e as expressões HEEx seguem as convenções do projeto.
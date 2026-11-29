# Contract Manager

Gerenciador de contratos com snapshots imutáveis, histórico encadeado por hashes e comparação granular de versões.

## Recursos

- Edição nativa de DOCX, com preservação do arquivo OOXML e versionamento imutável.
- Versões imutáveis protegidas também no PostgreSQL.
- Objetos de conteúdo imutáveis no estilo Git: hash SHA-256 com cabeçalho de tipo/tamanho,
  compressão zlib e deduplicação global de blobs.
- Hash encadeado da versão, diff por palavras para textos menores e por linhas com limite
  heurístico para arquivos grandes.
- Comparações executadas de forma assíncrona para não bloquear a montagem da LiveView.
- Controle de concorrência por versão-base e lock transacional.
- Histórico com paginação de metadados.
- Restauração sem sobrescrita: o conteúdo escolhido gera uma nova versão.
- Diff unificado e lado a lado, com alterações em nível de palavra.
- Autenticação Phoenix e papéis `viewer`, `editor` e `admin`.

## Desenvolvimento

Pré-requisitos: Elixir, Erlang/OTP, PostgreSQL, Node.js e npm.

```sh
mix setup
mix phx.server
```

A aplicação estará disponível em `http://localhost:4000`.

## Verificação

```sh
mix precommit
MIX_ENV=test mix assets.build
mix hex.audit
```

O context `ContractManager.Contracts` concentra todas as operações de persistência. A camada web não acessa o `Repo` diretamente.

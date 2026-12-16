# Banco de dados (Supabase)

Toda mudança no banco é um arquivo em `migrations/`, aplicado em ordem.
Não altere políticas, tabelas ou funções direto no SQL Editor: crie uma
migration nova, para o repositório sempre bater com produção.

## Migrations

| Arquivo | O que faz |
|---|---|
| `20261216000000_baseline.sql` | Retrato do banco de produção em 16/12/2026, antes das migrations. Em produção é só marcado como aplicado, nunca executado. |
| `20261217000000_phase1_rls_rewrite.sql` | Fase 1 da auditoria: reescreve todas as regras de acesso (RLS) do zero, cria as funções públicas `get_public_barbers`, `get_booked_slots` e `cancel_my_appointment`, protege o bucket de fotos e remove duas tabelas órfãs vazias. |

## Testes de RLS

`tests/rls_test.sql` verifica, para visitante, cliente, dono e dono de outra
barbearia, o que cada um pode ler e alterar. Roda num Postgres local comum
(sem Docker), usando `tests/supabase_stub.sql` para simular `auth.uid()` e o
Storage:

```bash
PGHOST=localhost PGUSER=postgres npm run test:rls
```

## Aplicar em produção

A migration da fase 1 precisa ir para produção junto com o deploy do
front-end desta mesma branch: as telas novas chamam as funções novas, e as
telas antigas leem tabelas que deixam de ser públicas.

1. Marcar a baseline como já aplicada: `supabase migration repair --status applied 20261216000000`
2. Aplicar a fase 1: `supabase db push`
3. Fazer o deploy do front-end logo em seguida.

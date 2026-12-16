# Banco de dados (Supabase)

Toda mudança no banco é um arquivo em `migrations/`, aplicado em ordem.
Não altere políticas, tabelas ou funções direto no SQL Editor: crie uma
migration nova, para o repositório sempre bater com produção.

## Migrations

| Arquivo | O que faz |
|---|---|
| `20261216000000_baseline.sql` | Retrato do banco de produção em 16/12/2026, antes das migrations. Em produção é só marcado como aplicado, nunca executado. |
| `20261216234053_phase1_rls_rewrite.sql` | Fase 1 da auditoria: reescreve todas as regras de acesso (RLS) do zero, cria as funções públicas `get_public_barbers`, `get_booked_slots` e `cancel_my_appointment`, protege o bucket de fotos e remove duas tabelas órfãs vazias. |
| `20261216234118_phase1_revoke_cancel_from_anon.sql` | Tira de visitantes sem login o acesso a `cancel_my_appointment`. |
| `20261217010000_phase2_plans_and_payments.sql` | Fase 2: tabela `saas_plans`, plano da barbearia só alterável pelo servidor, limites de plano por trigger, pedido da loja sempre pendente e assinatura com preço real. |

## Testes de RLS

`tests/rls_test.sql` verifica, para visitante, cliente, dono e dono de outra
barbearia, o que cada um pode ler e alterar. Roda num Postgres local comum
(sem Docker), usando `tests/supabase_stub.sql` para simular `auth.uid()` e o
Storage:

```bash
PGHOST=localhost PGUSER=postgres npm run test:rls
```

## Aplicar em produção

As três primeiras migrations acima já estão aplicadas em produção (16/12/2026), e o
histórico do Supabase (`supabase_migrations.schema_migrations`) usa as mesmas
versões dos nomes dos arquivos. Daqui em diante:

1. crie a migration nova em `migrations/` e rode `npm run test:rls`;
2. aplique com `supabase db push` (ou pelo PR, depois de aprovado);
3. se a migration mudar o que as telas leem, publique o front-end junto.

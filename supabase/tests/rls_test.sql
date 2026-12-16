-- RLS tests for the phase 1 rewrite. Run with: supabase/tests/run.sh
-- Each block runs as a given role/user and fails loudly if a rule is broken.
\set ON_ERROR_STOP on
\set QUIET on
\pset tuples_only on
\pset format unaligned

-- ---------------------------------------------------------------------------
-- Seed (as superuser, bypasses RLS)
-- ---------------------------------------------------------------------------
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'dono-a@test'),
  ('00000000-0000-0000-0000-0000000000b1', 'dono-b@test'),
  ('00000000-0000-0000-0000-0000000000c1', 'cliente1@test'),
  ('00000000-0000-0000-0000-0000000000c2', 'cliente2@test');

insert into public.barbershops (id, name, slug, user_id, plan) values
  ('10000000-0000-0000-0000-00000000000a', 'Shop A', 'shopa', '00000000-0000-0000-0000-0000000000a1', 'studio'),
  ('10000000-0000-0000-0000-00000000000b', 'Shop B', 'shopb', '00000000-0000-0000-0000-0000000000b1', 'starter');

insert into public.barbers (id, barbershop_id, name, full_name, cpf, address, active) values
  ('20000000-0000-0000-0000-00000000000a', '10000000-0000-0000-0000-00000000000a', 'Ze', 'Ze da Silva', '111.111.111-11', 'Rua A', true),
  ('20000000-0000-0000-0000-0000000000aa', '10000000-0000-0000-0000-00000000000a', 'Inativo', 'Inativo', null, null, false),
  ('20000000-0000-0000-0000-00000000000b', '10000000-0000-0000-0000-00000000000b', 'Bob', 'Bob B', '222.222.222-22', 'Rua B', true);

insert into public.services (id, barbershop_id, name, price, duration) values
  ('30000000-0000-0000-0000-00000000000a', '10000000-0000-0000-0000-00000000000a', 'Corte', 50, 30),
  ('30000000-0000-0000-0000-00000000000b', '10000000-0000-0000-0000-00000000000b', 'Corte B', 60, 30);

insert into public.customers (id, user_id, barbershop_id, name, email, whatsapp) values
  ('40000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000c1', '10000000-0000-0000-0000-00000000000a', 'Cliente 1', 'cliente1@test', '11911111111'),
  ('40000000-0000-0000-0000-0000000000c2', '00000000-0000-0000-0000-0000000000c2', '10000000-0000-0000-0000-00000000000a', 'Cliente 2', 'cliente2@test', '11922222222');

insert into public.appointments (id, barbershop_id, customer_id, service_id, barber_id, date, time, status, customer_name, customer_whatsapp) values
  ('50000000-0000-0000-0000-0000000000c1', '10000000-0000-0000-0000-00000000000a', '40000000-0000-0000-0000-0000000000c1', '30000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-00000000000a', current_date + 1, '10:00', 'Pendente', 'Cliente 1', '11911111111'),
  ('50000000-0000-0000-0000-0000000000c2', '10000000-0000-0000-0000-00000000000a', '40000000-0000-0000-0000-0000000000c2', '30000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-00000000000a', current_date + 1, '11:00', 'Pendente', 'Cliente 2', '11922222222'),
  ('50000000-0000-0000-0000-0000000000d1', '10000000-0000-0000-0000-00000000000a', '40000000-0000-0000-0000-0000000000c1', '30000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-00000000000a', current_date - 1, '10:00', 'Concluído', 'Cliente 1', '11911111111');

insert into public.products (id, barbershop_id, name, brand, volume_ml, price, description, photo_url, active) values
  ('60000000-0000-0000-0000-00000000000a', '10000000-0000-0000-0000-00000000000a', 'Pomada', 'X', 100, 40.00, 'd', 'u', true);

insert into public.subscriptions (id, customer_id, barbershop_id, plan_name, price, status) values
  ('70000000-0000-0000-0000-0000000000c2', '40000000-0000-0000-0000-0000000000c2', '10000000-0000-0000-0000-00000000000a', 'Mensal', 100, 'pending');

insert into public.plans (id, barbershop_id, name, price, active) values
  ('80000000-0000-0000-0000-00000000000a', '10000000-0000-0000-0000-00000000000a', 'Mensal', 100, true),
  ('80000000-0000-0000-0000-0000000000aa', '10000000-0000-0000-0000-00000000000a', 'Rascunho', 80, false);

insert into storage.buckets (id, name, public) values ('barbers', 'barbers', true) on conflict do nothing;
insert into storage.objects (bucket_id, name) values ('barbers', '10000000-0000-0000-0000-00000000000a/foto.png');

-- helper: expect a statement to be refused by RLS
create function pg_temp.expect_denied(sql text, label text) returns void language plpgsql as $$
begin
  begin
    execute sql;
  exception when insufficient_privilege or check_violation or raise_exception or no_data_found then
    raise notice 'ok   %', label;
    return;
  end;
  raise exception 'FAIL % (statement was allowed)', label;
end $$;

create function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin
  if cond is not true then raise exception 'FAIL %', label; end if;
  raise notice 'ok   %', label;
end $$;

grant execute on all functions in schema pg_temp to anon, authenticated;

-- ---------------------------------------------------------------------------
-- Visitante sem login
-- ---------------------------------------------------------------------------
begin;
set local role anon;
select pg_temp.check((select count(*) from public.appointments) = 0, 'anon nao le agendamentos');
select pg_temp.check((select count(*) from public.barbers) = 0, 'anon nao le tabela barbers (CPF)');
select pg_temp.check((select count(*) from public.customers) = 0, 'anon nao le clientes');
select pg_temp.check((select count(*) from public.subscriptions) = 0, 'anon nao le assinaturas');
select pg_temp.check((select count(*) from public.product_sales) = 0, 'anon nao le pedidos');
select pg_temp.check((select count(*) from public.barbershops) = 2, 'anon le barbearias (catalogo)');
select pg_temp.check((select count(*) from public.services) = 2, 'anon le servicos');
select pg_temp.check((select count(*) from public.plans) = 1, 'anon le so planos ativos');
select pg_temp.check((select count(*) from public.get_public_barbers('10000000-0000-0000-0000-00000000000a')) = 1, 'anon ve barbeiros ativos pela funcao publica');
select pg_temp.check((select count(*) from public.get_booked_slots('10000000-0000-0000-0000-00000000000a', current_date, current_date + 30)) = 2, 'anon ve horarios ocupados futuros');
select pg_temp.expect_denied($$insert into public.appointments (barbershop_id, customer_id, service_id, barber_id, date, time, status) values ('10000000-0000-0000-0000-00000000000a', '40000000-0000-0000-0000-0000000000c1', '30000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-00000000000a', current_date + 2, '10:00', 'Pendente')$$, 'anon nao cria agendamento');
select pg_temp.expect_denied($$insert into public.subscriptions (customer_id, barbershop_id, plan_name, price, status) values ('40000000-0000-0000-0000-0000000000c1', '10000000-0000-0000-0000-00000000000a', 'X', 0, 'active')$$, 'anon nao cria assinatura');
select pg_temp.expect_denied($$insert into public.product_sales (customer_id, barbershop_id, product_id, quantity, price_at_purchase) values ('40000000-0000-0000-0000-0000000000c1', '10000000-0000-0000-0000-00000000000a', '60000000-0000-0000-0000-00000000000a', 1, 40)$$, 'anon nao cria pedido');
select pg_temp.expect_denied($$select public.cancel_my_appointment('50000000-0000-0000-0000-0000000000c1')$$, 'anon nao cancela agendamento');
select pg_temp.check(not has_function_privilege('anon', 'public.cancel_my_appointment(uuid)', 'execute'), 'anon nem consegue chamar cancel_my_appointment');
insert into public.evaluations (company_name) values ('lead');
select pg_temp.check(true, 'anon envia formulario de contato');
rollback;

-- anon UPDATE: precisa afetar 0 linhas
begin;
set local role anon;
update public.appointments set status = 'Cancelado';
reset role;
select pg_temp.check((select count(*) from public.appointments where status = 'Cancelado') = 0, 'anon nao altera agendamentos');
rollback;

-- ---------------------------------------------------------------------------
-- Cliente 1 (barbearia A)
-- ---------------------------------------------------------------------------
begin;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000c1';
select pg_temp.check((select count(*) from public.appointments) = 2, 'cliente le so os proprios agendamentos');
select pg_temp.check((select count(*) from public.customers) = 1, 'cliente le so o proprio perfil');
select pg_temp.check((select count(*) from public.subscriptions) = 0, 'cliente nao le assinatura de outro');
select pg_temp.check((select count(*) from public.barbers) = 0, 'cliente nao le tabela barbers');
insert into public.appointments (barbershop_id, customer_id, service_id, barber_id, date, time, status) values ('10000000-0000-0000-0000-00000000000a', '40000000-0000-0000-0000-0000000000c1', '30000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-00000000000a', current_date + 2, '10:00', 'Pendente');
select pg_temp.check(true, 'cliente agenda para si');
select pg_temp.expect_denied($$insert into public.appointments (barbershop_id, customer_id, service_id, barber_id, date, time, status) values ('10000000-0000-0000-0000-00000000000a', '40000000-0000-0000-0000-0000000000c2', '30000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-00000000000a', current_date + 2, '11:00', 'Pendente')$$, 'cliente nao agenda em nome de outro');
select pg_temp.expect_denied($$insert into public.appointments (barbershop_id, customer_id, service_id, barber_id, date, time, status) values ('10000000-0000-0000-0000-00000000000a', '40000000-0000-0000-0000-0000000000c1', '30000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-00000000000a', current_date + 2, '12:00', 'Confirmado')$$, 'cliente nao agenda ja confirmado');
select pg_temp.expect_denied($$insert into public.appointments (barbershop_id, customer_id, service_id, barber_id, date, time, status) values ('10000000-0000-0000-0000-00000000000a', '40000000-0000-0000-0000-0000000000c1', '30000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-00000000000b', current_date + 2, '12:00', 'Pendente')$$, 'cliente nao usa barbeiro de outra barbearia');
select pg_temp.expect_denied($$insert into public.appointments (barbershop_id, customer_id, service_id, barber_id, date, time, status) values ('10000000-0000-0000-0000-00000000000a', '40000000-0000-0000-0000-0000000000c1', '30000000-0000-0000-0000-00000000000a', '20000000-0000-0000-0000-0000000000aa', current_date + 2, '12:00', 'Pendente')$$, 'cliente nao agenda com barbeiro inativo');
select pg_temp.expect_denied($$insert into public.appointments (barbershop_id, customer_id, service_id, barber_id, date, time, status) values ('10000000-0000-0000-0000-00000000000b', '40000000-0000-0000-0000-0000000000c1', '30000000-0000-0000-0000-00000000000b', '20000000-0000-0000-0000-00000000000b', current_date + 2, '12:00', 'Pendente')$$, 'cliente nao agenda em barbearia onde nao tem perfil');
select public.cancel_my_appointment('50000000-0000-0000-0000-0000000000c1');
select pg_temp.check((select status from public.appointments where id = '50000000-0000-0000-0000-0000000000c1') = 'Cancelado', 'cliente cancela o proprio agendamento');
select pg_temp.expect_denied($$select public.cancel_my_appointment('50000000-0000-0000-0000-0000000000c2')$$, 'cliente nao cancela agendamento de outro');
select pg_temp.expect_denied($$select public.cancel_my_appointment('50000000-0000-0000-0000-0000000000d1')$$, 'cliente nao cancela agendamento ja concluido');
insert into public.subscriptions (customer_id, barbershop_id, plan_name, price, status) values ('40000000-0000-0000-0000-0000000000c1', '10000000-0000-0000-0000-00000000000a', 'Mensal', 100, 'pending');
select pg_temp.check(true, 'cliente solicita assinatura para si');
select pg_temp.expect_denied($$insert into public.subscriptions (customer_id, barbershop_id, plan_name, price, status) values ('40000000-0000-0000-0000-0000000000c1', '10000000-0000-0000-0000-00000000000a', 'Mensal', 0, 'active')$$, 'cliente nao cria assinatura ja ativa');
insert into public.product_sales (customer_id, barbershop_id, product_id, quantity, price_at_purchase) values ('40000000-0000-0000-0000-0000000000c1', '10000000-0000-0000-0000-00000000000a', '60000000-0000-0000-0000-00000000000a', 1, 40.00);
select pg_temp.check(true, 'cliente faz pedido pelo preco certo');
select pg_temp.expect_denied($$insert into public.product_sales (customer_id, barbershop_id, product_id, quantity, price_at_purchase) values ('40000000-0000-0000-0000-0000000000c1', '10000000-0000-0000-0000-00000000000a', '60000000-0000-0000-0000-00000000000a', 1, 0.01)$$, 'cliente nao escolhe o preco do produto');
update public.subscriptions set status = 'active';
update public.appointments set status = 'Concluído';
reset role;
select pg_temp.check((select count(*) from public.subscriptions where status = 'active') = 0, 'cliente nao ativa assinatura');
select pg_temp.check((select count(*) from public.appointments where status = 'Concluído') = 1, 'cliente nao muda status de agendamento');
rollback;

-- ---------------------------------------------------------------------------
-- Dono da barbearia A
-- ---------------------------------------------------------------------------
begin;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000a1';
select pg_temp.check((select count(*) from public.appointments) = 3, 'dono le agendamentos da barbearia');
select pg_temp.check((select count(*) from public.barbers) = 2, 'dono le os proprios barbeiros (com dados pessoais)');
select pg_temp.check((select count(*) from public.customers) = 2, 'dono le clientes da barbearia');
select pg_temp.check((select count(*) from public.plans) = 2, 'dono ve planos inativos');
update public.subscriptions set status = 'active' where id = '70000000-0000-0000-0000-0000000000c2';
select pg_temp.check((select status from public.subscriptions where id = '70000000-0000-0000-0000-0000000000c2') = 'active', 'dono ativa assinatura (antes falhava em silencio)');
update public.appointments set status = 'Confirmado' where id = '50000000-0000-0000-0000-0000000000c2';
select pg_temp.check((select status from public.appointments where id = '50000000-0000-0000-0000-0000000000c2') = 'Confirmado', 'dono confirma agendamento');
select pg_temp.expect_denied($$insert into public.barbers (barbershop_id, name) values ('10000000-0000-0000-0000-00000000000b', 'Intruso')$$, 'dono nao cria barbeiro em outra barbearia');
select pg_temp.expect_denied($$update public.appointments set barbershop_id = '10000000-0000-0000-0000-00000000000b' where id = '50000000-0000-0000-0000-0000000000c2'$$, 'dono nao move agendamento para outra barbearia');
insert into storage.objects (bucket_id, name) values ('barbers', '10000000-0000-0000-0000-00000000000a/nova.png');
select pg_temp.check(true, 'dono envia foto para a pasta da barbearia');
select pg_temp.expect_denied($$insert into storage.objects (bucket_id, name) values ('barbers', '10000000-0000-0000-0000-00000000000b/hack.png')$$, 'dono nao envia foto para pasta de outra barbearia');
rollback;

-- ---------------------------------------------------------------------------
-- Dono da barbearia B (não pode ver nada da A)
-- ---------------------------------------------------------------------------
begin;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000b1';
select pg_temp.check((select count(*) from public.appointments) = 0, 'outro dono nao le agendamentos da A');
select pg_temp.check((select count(*) from public.customers) = 0, 'outro dono nao le clientes da A');
select pg_temp.check((select count(*) from public.barbers) = 1, 'outro dono le so os proprios barbeiros');
delete from storage.objects where name like '10000000-0000-0000-0000-00000000000a/%';
update public.barbershops set name = 'Invadida' where id = '10000000-0000-0000-0000-00000000000a';
reset role;
select pg_temp.check((select count(*) from storage.objects where name like '10000000-0000-0000-0000-00000000000a/%') = 1, 'outro dono nao apaga fotos da A');
select pg_temp.check((select name from public.barbershops where id = '10000000-0000-0000-0000-00000000000a') = 'Shop A', 'outro dono nao altera barbearia da A');
rollback;

-- ---------------------------------------------------------------------------
-- Fase 2: plano da barbearia, limites do plano e pagamentos
-- ---------------------------------------------------------------------------
begin;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000b1';
select pg_temp.expect_denied($$update public.barbershops set plan = 'studio' where id = '10000000-0000-0000-0000-00000000000b'$$, 'dono nao troca o proprio plano');
update public.barbershops set name = 'Shop B Nova', phone = '1133334444' where id = '10000000-0000-0000-0000-00000000000b';
select pg_temp.check((select name from public.barbershops where id = '10000000-0000-0000-0000-00000000000b') = 'Shop B Nova', 'dono edita nome e telefone da barbearia');
-- Starter: ate 2 barbeiros ativos (a B ja tem 1)
insert into public.barbers (id, barbershop_id, name) values ('20000000-0000-0000-0000-0000000000b2', '10000000-0000-0000-0000-00000000000b', 'Segundo');
select pg_temp.check(true, 'starter cria o 2o barbeiro');
select pg_temp.expect_denied($$insert into public.barbers (barbershop_id, name) values ('10000000-0000-0000-0000-00000000000b', 'Terceiro')$$, 'starter nao cria o 3o barbeiro ativo');
insert into public.barbers (id, barbershop_id, name, active) values ('20000000-0000-0000-0000-0000000000b3', '10000000-0000-0000-0000-00000000000b', 'Reserva', false);
select pg_temp.check(true, 'starter cria barbeiro inativo alem do limite');
select pg_temp.expect_denied($$update public.barbers set active = true where id = '20000000-0000-0000-0000-0000000000b3'$$, 'starter nao reativa barbeiro alem do limite');
update public.barbers set full_name = 'Segundo Silva' where id = '20000000-0000-0000-0000-0000000000b2';
select pg_temp.check(true, 'starter edita barbeiro ativo no limite');
-- Starter: ate 5 servicos (a B ja tem 1)
insert into public.services (barbershop_id, name, price) select '10000000-0000-0000-0000-00000000000b', 'S' || g, 10 from generate_series(2, 5) g;
select pg_temp.check((select count(*) from public.services where barbershop_id = '10000000-0000-0000-0000-00000000000b') = 5, 'starter cria ate 5 servicos');
select pg_temp.expect_denied($$insert into public.services (barbershop_id, name, price) values ('10000000-0000-0000-0000-00000000000b', 'S6', 10)$$, 'starter nao cria o 6o servico');
select pg_temp.expect_denied($$insert into public.products (barbershop_id, name, brand, volume_ml, price, description, photo_url) values ('10000000-0000-0000-0000-00000000000b', 'P', 'X', 1, 1, 'd', 'u')$$, 'starter nao vende produtos');
select pg_temp.expect_denied($$insert into public.plans (barbershop_id, name, price) values ('10000000-0000-0000-0000-00000000000b', 'VIP', 50)$$, 'starter nao cria plano para clientes');
rollback;

begin;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000a1';
insert into public.barbers (barbershop_id, name) select '10000000-0000-0000-0000-00000000000a', 'B' || g from generate_series(1, 6) g;
select pg_temp.check(true, 'studio cria barbeiros sem limite');
insert into public.plans (barbershop_id, name, price) values ('10000000-0000-0000-0000-00000000000a', 'VIP', 150);
select pg_temp.check(true, 'studio cria plano para clientes');
rollback;

begin;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000a1';
select pg_temp.expect_denied($$insert into public.barbershops (name, user_id, slug, plan) values ('Outra', '00000000-0000-0000-0000-0000000000a1', 'outra', 'studio')$$, 'cadastro nao escolhe o plano');
insert into public.barbershops (name, user_id, slug) values ('Outra', '00000000-0000-0000-0000-0000000000a1', 'outra');
reset role;
select pg_temp.check((select plan from public.barbershops where slug = 'outra') = 'starter', 'barbearia nova nasce no starter');
rollback;

begin;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-0000-0000-0000000000c1';
select pg_temp.expect_denied($$insert into public.product_sales (customer_id, barbershop_id, product_id, quantity, price_at_purchase, payment_method, payment_status) values ('40000000-0000-0000-0000-0000000000c1', '10000000-0000-0000-0000-00000000000a', '60000000-0000-0000-0000-00000000000a', 1, 40.00, 'online', 'paid')$$, 'cliente nao grava pedido como pago');
select pg_temp.expect_denied($$insert into public.subscriptions (customer_id, barbershop_id, plan_name, price, status) values ('40000000-0000-0000-0000-0000000000c1', '10000000-0000-0000-0000-00000000000a', 'Mensal', 1, 'pending')$$, 'cliente nao escolhe o preco da assinatura');
select pg_temp.expect_denied($$insert into public.subscriptions (customer_id, barbershop_id, plan_name, price, status) values ('40000000-0000-0000-0000-0000000000c1', '10000000-0000-0000-0000-00000000000a', 'Rascunho', 80, 'pending')$$, 'cliente nao assina plano inativo');
rollback;

\echo 'Todos os testes de RLS passaram.'

-- Fase 1 da auditoria: segurança dos dados.
--
-- Por que existe: as políticas de RLS foram criadas uma a uma, por tentativa e
-- erro, e várias liberavam a tabela inteira com `true`. No Postgres, políticas
-- permissivas se somam com OU, então a mais aberta sempre vencia. Esta
-- migration apaga TODAS as políticas das tabelas públicas e recria do zero,
-- uma por ação, com a regra de cada papel:
--
--   visitante (anon)       : lê o catálogo público (barbearia, serviços,
--                            horários, planos, produtos) e envia formulários
--                            de contato. Nada mais.
--   cliente (authenticated): lê e cria só o que é dele (perfil, agendamentos,
--                            assinaturas, pedidos), sempre na barbearia certa.
--   dono    (authenticated): lê e altera tudo da barbearia que é dele.
--
-- Dados que a página pública precisa mas que estão em tabelas privadas são
-- expostos por funções com colunas escolhidas a dedo:
--   get_public_barbers(barbearia)   -> nome, foto e bio (sem CPF, endereço...)
--   get_booked_slots(barbearia,...) -> barbeiro + data + hora ocupados
--                                      (sem nome nem telefone do cliente)
--   cancel_my_appointment(id)       -> o cliente só pode cancelar o próprio

begin;

-- ---------------------------------------------------------------------------
-- 1. Funções auxiliares (schema privado, fora da API)
-- ---------------------------------------------------------------------------

create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to anon, authenticated;

-- O usuário logado é dono desta barbearia?
create or replace function private.owns_barbershop(p_barbershop_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.barbershops b
    where b.id = p_barbershop_id
      and b.user_id = (select auth.uid())
  );
$$;

-- Perfis de cliente (um por barbearia) do usuário logado.
-- SECURITY DEFINER evita recursão entre as políticas de customers e as das
-- tabelas que apontam para customers.
create or replace function private.my_customer_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select c.id from public.customers c
  where c.user_id = (select auth.uid());
$$;

-- O perfil de cliente pertence ao usuário logado E a esta barbearia?
create or replace function private.is_my_customer_in_shop(p_customer_id uuid, p_barbershop_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.customers c
    where c.id = p_customer_id
      and c.barbershop_id = p_barbershop_id
      and c.user_id = (select auth.uid())
  );
$$;

-- O barbeiro (ativo) e o serviço pertencem a esta barbearia?
-- Precisa ser SECURITY DEFINER porque o cliente não lê a tabela barbers.
create or replace function private.barber_and_service_in_shop(p_barber_id uuid, p_service_id uuid, p_barbershop_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
      select 1 from public.barbers b
      where b.id = p_barber_id and b.barbershop_id = p_barbershop_id and b.active
    )
    and exists (
      select 1 from public.services s
      where s.id = p_service_id and s.barbershop_id = p_barbershop_id
    );
$$;

create or replace function private.owns_plan(p_plan_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.plans p
    join public.barbershops b on b.id = p.barbershop_id
    where p.id = p_plan_id
      and b.user_id = (select auth.uid())
  );
$$;

revoke all on all functions in schema private from public;
grant execute on all functions in schema private to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Apagar todas as políticas atuais das tabelas públicas
-- ---------------------------------------------------------------------------

do $$
declare
  pol record;
begin
  for pol in
    select policyname, tablename from pg_policies where schemaname = 'public'
  loop
    execute format('drop policy %I on public.%I', pol.policyname, pol.tablename);
  end loop;
end
$$;

-- ---------------------------------------------------------------------------
-- 3. Tabelas órfãs (sem uso no código e vazias em produção)
-- ---------------------------------------------------------------------------

drop table if exists public."customers (consumidor final)";
drop table if exists public.schedule_settings;

-- ---------------------------------------------------------------------------
-- 4. Catálogo público: barbershops, services, business_hours, plans,
--    plan_services, products
-- ---------------------------------------------------------------------------

-- barbershops
create policy "barbershops: leitura publica" on public.barbershops
  for select to anon, authenticated using (true);
create policy "barbershops: dono cria a propria" on public.barbershops
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "barbershops: dono altera a propria" on public.barbershops
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy "barbershops: dono apaga a propria" on public.barbershops
  for delete to authenticated using (user_id = (select auth.uid()));

-- services
create policy "services: leitura publica" on public.services
  for select to anon, authenticated using (true);
create policy "services: dono cria" on public.services
  for insert to authenticated with check ((select private.owns_barbershop(barbershop_id)));
create policy "services: dono altera" on public.services
  for update to authenticated
  using ((select private.owns_barbershop(barbershop_id)))
  with check ((select private.owns_barbershop(barbershop_id)));
create policy "services: dono apaga" on public.services
  for delete to authenticated using ((select private.owns_barbershop(barbershop_id)));

-- business_hours
create policy "business_hours: leitura publica" on public.business_hours
  for select to anon, authenticated using (true);
create policy "business_hours: dono cria" on public.business_hours
  for insert to authenticated with check ((select private.owns_barbershop(barbershop_id)));
create policy "business_hours: dono altera" on public.business_hours
  for update to authenticated
  using ((select private.owns_barbershop(barbershop_id)))
  with check ((select private.owns_barbershop(barbershop_id)));
create policy "business_hours: dono apaga" on public.business_hours
  for delete to authenticated using ((select private.owns_barbershop(barbershop_id)));

-- plans (planos de assinatura que a barbearia vende ao cliente final)
create policy "plans: leitura publica dos ativos, dono ve todos" on public.plans
  for select to anon, authenticated
  using (active or (select private.owns_barbershop(barbershop_id)));
create policy "plans: dono cria" on public.plans
  for insert to authenticated with check ((select private.owns_barbershop(barbershop_id)));
create policy "plans: dono altera" on public.plans
  for update to authenticated
  using ((select private.owns_barbershop(barbershop_id)))
  with check ((select private.owns_barbershop(barbershop_id)));
create policy "plans: dono apaga" on public.plans
  for delete to authenticated using ((select private.owns_barbershop(barbershop_id)));

-- plan_services
create policy "plan_services: leitura publica" on public.plan_services
  for select to anon, authenticated using (true);
create policy "plan_services: dono cria" on public.plan_services
  for insert to authenticated with check ((select private.owns_plan(plan_id)));
create policy "plan_services: dono altera" on public.plan_services
  for update to authenticated
  using ((select private.owns_plan(plan_id)))
  with check ((select private.owns_plan(plan_id)));
create policy "plan_services: dono apaga" on public.plan_services
  for delete to authenticated using ((select private.owns_plan(plan_id)));

-- products
create policy "products: leitura publica dos ativos, dono ve todos" on public.products
  for select to anon, authenticated
  using (active or (select private.owns_barbershop(barbershop_id)));
create policy "products: dono cria" on public.products
  for insert to authenticated with check ((select private.owns_barbershop(barbershop_id)));
create policy "products: dono altera" on public.products
  for update to authenticated
  using ((select private.owns_barbershop(barbershop_id)))
  with check ((select private.owns_barbershop(barbershop_id)));
create policy "products: dono apaga" on public.products
  for delete to authenticated using ((select private.owns_barbershop(barbershop_id)));

-- ---------------------------------------------------------------------------
-- 5. barbers: dados pessoais (CPF, endereço, comissão) só para o dono
-- ---------------------------------------------------------------------------

create policy "barbers: dono le" on public.barbers
  for select to authenticated using ((select private.owns_barbershop(barbershop_id)));
create policy "barbers: dono cria" on public.barbers
  for insert to authenticated with check ((select private.owns_barbershop(barbershop_id)));
create policy "barbers: dono altera" on public.barbers
  for update to authenticated
  using ((select private.owns_barbershop(barbershop_id)))
  with check ((select private.owns_barbershop(barbershop_id)));
create policy "barbers: dono apaga" on public.barbers
  for delete to authenticated using ((select private.owns_barbershop(barbershop_id)));

-- Perfil público dos barbeiros ativos de uma barbearia.
create or replace function public.get_public_barbers(p_barbershop_id uuid)
returns table (id uuid, barbershop_id uuid, name text, full_name text, photo_url text, bio text)
language sql
stable
security definer
set search_path = ''
as $$
  select b.id, b.barbershop_id, b.name, b.full_name, b.photo_url, b.bio
  from public.barbers b
  where b.barbershop_id = p_barbershop_id
    and b.active
  order by b.created_at;
$$;

revoke all on function public.get_public_barbers(uuid) from public;
grant execute on function public.get_public_barbers(uuid) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 6. customers: o cliente vê o próprio perfil, o dono vê os da barbearia
-- ---------------------------------------------------------------------------

create policy "customers: cliente le o proprio, dono le os da barbearia" on public.customers
  for select to authenticated
  using (user_id = (select auth.uid()) or (select private.owns_barbershop(barbershop_id)));
create policy "customers: cliente cria o proprio" on public.customers
  for insert to authenticated with check (user_id = (select auth.uid()));
create policy "customers: cliente altera o proprio" on public.customers
  for update to authenticated
  using (user_id = (select auth.uid()))
  with check (user_id = (select auth.uid()));
create policy "customers: dono altera os da barbearia" on public.customers
  for update to authenticated
  using ((select private.owns_barbershop(barbershop_id)))
  with check ((select private.owns_barbershop(barbershop_id)));

-- ---------------------------------------------------------------------------
-- 7. appointments
-- ---------------------------------------------------------------------------

create policy "appointments: cliente le os proprios, dono le os da barbearia" on public.appointments
  for select to authenticated
  using (
    customer_id in (select private.my_customer_ids())
    or (select private.owns_barbershop(barbershop_id))
  );

-- O cliente só agenda para si mesmo, na barbearia do próprio perfil, com
-- barbeiro e serviço dessa barbearia, e sempre como 'Pendente'.
create policy "appointments: cliente agenda para si" on public.appointments
  for insert to authenticated
  with check (
    status = 'Pendente'
    and private.is_my_customer_in_shop(customer_id, barbershop_id)
    and private.barber_and_service_in_shop(barber_id, service_id, barbershop_id)
  );

create policy "appointments: dono altera os da barbearia" on public.appointments
  for update to authenticated
  using ((select private.owns_barbershop(barbershop_id)))
  with check ((select private.owns_barbershop(barbershop_id)));
create policy "appointments: dono apaga os da barbearia" on public.appointments
  for delete to authenticated using ((select private.owns_barbershop(barbershop_id)));

-- Horários ocupados de uma barbearia, sem dados do cliente.
create or replace function public.get_booked_slots(p_barbershop_id uuid, p_from date, p_to date)
returns table (barber_id uuid, date date, "time" text)
language sql
stable
security definer
set search_path = ''
as $$
  select a.barber_id, a.date, a.time
  from public.appointments a
  where a.barbershop_id = p_barbershop_id
    and a.date between p_from and p_to
    and a.status is distinct from 'Cancelado';
$$;

revoke all on function public.get_booked_slots(uuid, date, date) from public;
grant execute on function public.get_booked_slots(uuid, date, date) to anon, authenticated;

-- O cliente cancela só o próprio agendamento, e só se ainda não foi concluído.
create or replace function public.cancel_my_appointment(p_appointment_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.appointments a
     set status = 'Cancelado'
   where a.id = p_appointment_id
     and a.customer_id in (select private.my_customer_ids())
     and a.status in ('Pendente', 'Confirmado');

  if not found then
    raise exception 'Agendamento não encontrado ou não pode mais ser cancelado'
      using errcode = 'P0002';
  end if;
end;
$$;

revoke all on function public.cancel_my_appointment(uuid) from public;
grant execute on function public.cancel_my_appointment(uuid) to authenticated;

-- ---------------------------------------------------------------------------
-- 8. subscriptions (assinatura do cliente final num plano da barbearia)
-- ---------------------------------------------------------------------------

create policy "subscriptions: cliente le as proprias, dono le as da barbearia" on public.subscriptions
  for select to authenticated
  using (
    customer_id in (select private.my_customer_ids())
    or (select private.owns_barbershop(barbershop_id))
  );
create policy "subscriptions: cliente solicita para si" on public.subscriptions
  for insert to authenticated
  with check (
    status = 'pending'
    and private.is_my_customer_in_shop(customer_id, barbershop_id)
  );
create policy "subscriptions: dono altera as da barbearia" on public.subscriptions
  for update to authenticated
  using ((select private.owns_barbershop(barbershop_id)))
  with check ((select private.owns_barbershop(barbershop_id)));
create policy "subscriptions: dono apaga as da barbearia" on public.subscriptions
  for delete to authenticated using ((select private.owns_barbershop(barbershop_id)));

-- ---------------------------------------------------------------------------
-- 9. product_sales (pedidos da loja)
-- ---------------------------------------------------------------------------

create policy "product_sales: cliente le os proprios, dono le os da barbearia" on public.product_sales
  for select to authenticated
  using (
    customer_id in (select private.my_customer_ids())
    or (select private.owns_barbershop(barbershop_id))
  );

-- O preço gravado tem que ser o preço do produto, e o produto tem que ser
-- da mesma barbearia. (O status de pagamento é tratado na fase 2, junto com
-- a remoção do pagamento simulado.)
create policy "product_sales: cliente faz pedido para si" on public.product_sales
  for insert to authenticated
  with check (
    status = 'pending'
    and quantity > 0
    and private.is_my_customer_in_shop(customer_id, barbershop_id)
    and exists (
      select 1 from public.products p
      where p.id = product_id
        and p.barbershop_id = product_sales.barbershop_id
        and p.active
        and p.price = product_sales.price_at_purchase
    )
  );

create policy "product_sales: dono altera os da barbearia" on public.product_sales
  for update to authenticated
  using ((select private.owns_barbershop(barbershop_id)))
  with check ((select private.owns_barbershop(barbershop_id)));
create policy "product_sales: dono apaga os da barbearia" on public.product_sales
  for delete to authenticated using ((select private.owns_barbershop(barbershop_id)));

-- ---------------------------------------------------------------------------
-- 10. Formulários de contato da landing (só envio, ninguém lê pela API)
-- ---------------------------------------------------------------------------

create policy "evaluations: envio publico" on public.evaluations
  for insert to anon, authenticated with check (true);
create policy "diagnostics: envio publico" on public.diagnostics
  for insert to anon, authenticated with check (true);

-- ---------------------------------------------------------------------------
-- 11. Storage: fotos dos barbeiros, cada dono só mexe na pasta da sua barbearia
--     (o código já grava em "<barbershop_id>/<arquivo>")
-- ---------------------------------------------------------------------------

drop policy if exists "Acesso Publico Leitura" on storage.objects;
drop policy if exists "Fotos de barbeiros publicas" on storage.objects;
drop policy if exists "Permitir Uploads Autenticados" on storage.objects;
drop policy if exists "Permitir Updates Autenticados" on storage.objects;
drop policy if exists "Permitir Deletes Autenticados" on storage.objects;
drop policy if exists "Dono pode gerenciar fotos de barbeiros" on storage.objects;
drop policy if exists "Public read access for barber photos" on storage.objects;
drop policy if exists "Authenticated users can upload barber photos" on storage.objects;
drop policy if exists "Authenticated owners can manage barber photos" on storage.objects;

-- O bucket é público: as fotos abrem pela URL sem precisar de política de
-- leitura. A política abaixo só controla listar/sobrescrever pela API.
create policy "barbers bucket: dono le a pasta da barbearia" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'barbers'
    and exists (
      select 1 from public.barbershops b
      where b.id::text = (storage.foldername(objects.name))[1]
        and b.user_id = (select auth.uid())
    )
  );
create policy "barbers bucket: dono envia para a pasta da barbearia" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'barbers'
    and exists (
      select 1 from public.barbershops b
      where b.id::text = (storage.foldername(objects.name))[1]
        and b.user_id = (select auth.uid())
    )
  );
create policy "barbers bucket: dono altera a pasta da barbearia" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'barbers'
    and exists (
      select 1 from public.barbershops b
      where b.id::text = (storage.foldername(objects.name))[1]
        and b.user_id = (select auth.uid())
    )
  )
  with check (
    bucket_id = 'barbers'
    and exists (
      select 1 from public.barbershops b
      where b.id::text = (storage.foldername(objects.name))[1]
        and b.user_id = (select auth.uid())
    )
  );
create policy "barbers bucket: dono apaga da pasta da barbearia" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'barbers'
    and exists (
      select 1 from public.barbershops b
      where b.id::text = (storage.foldername(objects.name))[1]
        and b.user_id = (select auth.uid())
    )
  );

-- ---------------------------------------------------------------------------
-- 12. Função do Supabase exposta sem necessidade na API
-- ---------------------------------------------------------------------------

-- rls_auto_enable é a função do event trigger que liga RLS em tabelas novas.
-- Ela continua funcionando como trigger; só deixa de ser chamável via /rpc.
revoke execute on function public.rls_auto_enable() from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 13. Índices para as colunas usadas nas políticas
-- ---------------------------------------------------------------------------

create index if not exists idx_barbershops_user on public.barbershops (user_id);
create index if not exists idx_barbers_barbershop on public.barbers (barbershop_id);
create index if not exists idx_services_barbershop on public.services (barbershop_id);
create index if not exists idx_plans_barbershop on public.plans (barbershop_id);
create index if not exists idx_plan_services_plan on public.plan_services (plan_id);
create index if not exists idx_product_sales_customer on public.product_sales (customer_id);
create index if not exists idx_appointments_barber_date on public.appointments (barber_id, date);

commit;

-- Fase 2 da auditoria: dinheiro e planos.
--
-- Por que existe:
--   1. O plano da barbearia (barbershops.plan) era uma coluna comum. O
--      cadastro gravava o plano que vinha na URL, e o dono podia trocá-lo
--      pelo console do navegador. Ou seja, dava para usar o Studio sem pagar.
--   2. Os limites de cada plano (barbeiros, serviços, produtos, planos para
--      clientes) só eram checados no navegador.
--   3. A loja gravava o pedido como "pago" depois de um pagamento simulado, e
--      o cliente podia criar assinatura com qualquer preço.
--
-- O que muda:
--   - public.saas_plans: tabela com os planos e limites. É a fonte de verdade
--     do banco. O front-end espelha em lib/plan-features.js.
--   - barbershops.plan só aceita starter/pro/studio, e o navegador não pode
--     mais gravar nem alterar essa coluna. Só o servidor (service_role) pode,
--     depois que um pagamento for confirmado.
--   - Triggers garantem os limites do plano ao criar barbeiros, serviços,
--     produtos e planos para clientes.
--   - Pedido da loja nasce sempre "pendente, pagamento na retirada". Quem
--     marca como pago é o dono, no painel.
--   - Assinatura do cliente precisa ter o nome e o preço de um plano ativo da
--     barbearia.

-- ---------------------------------------------------------------------------
-- 1. Catálogo de planos do SaaS
-- ---------------------------------------------------------------------------

create table public.saas_plans (
  id text primary key,
  label text not null,
  price numeric(10,2) not null check (price >= 0),
  max_barbers integer check (max_barbers > 0),     -- null = ilimitado
  max_services integer check (max_services > 0),   -- null = ilimitado
  has_products boolean not null,
  has_client_plans boolean not null
);

insert into public.saas_plans (id, label, price, max_barbers, max_services, has_products, has_client_plans) values
  ('starter', 'Starter',  39, 2,    5,    false, false),
  ('pro',     'Pro',      69, 5,    null, true,  false),
  ('studio',  'Studio',  119, null, null, true,  true);

alter table public.saas_plans enable row level security;
create policy "saas_plans: leitura publica" on public.saas_plans
  for select to anon, authenticated using (true);
revoke insert, update, delete, truncate on public.saas_plans from anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. barbershops.plan: valores válidos e só o servidor altera
-- ---------------------------------------------------------------------------

-- Nomes antigos -> nomes atuais (basic/plus/premium eram os nomes da v1).
-- Nenhuma barbearia muda de nível: só o nome é atualizado.
update public.barbershops
   set plan = case plan
                when 'basic'   then 'starter'
                when 'plus'    then 'pro'
                when 'premium' then 'studio'
                else plan
              end;
update public.barbershops set plan = 'starter' where plan is null;

alter table public.barbershops
  alter column plan set default 'starter',
  alter column plan set not null,
  add constraint barbershops_plan_fkey foreign key (plan) references public.saas_plans(id);

-- Privilégio por coluna: o dono cria e edita os dados da barbearia, mas não
-- o plano (nem o dono, nem a data de criação). As políticas de RLS da fase 1
-- continuam decidindo QUAIS linhas; isto decide QUAIS colunas.
revoke insert, update on public.barbershops from anon, authenticated;
grant insert (name, owner_name, user_id, slug, phone, commercial_email) on public.barbershops to authenticated;
grant update (name, owner_name, phone, commercial_email) on public.barbershops to authenticated;

-- ---------------------------------------------------------------------------
-- 3. Limites do plano garantidos pelo banco
-- ---------------------------------------------------------------------------

create or replace function private.plan_of(p_barbershop_id uuid)
returns public.saas_plans
language sql
stable
security definer
set search_path = ''
as $$
  select sp.*
  from public.barbershops b
  join public.saas_plans sp on sp.id = b.plan
  where b.id = p_barbershop_id;
$$;

create or replace function private.enforce_plan_limits()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  limits public.saas_plans;
  current_count integer;
begin
  -- Serializa inserções da mesma barbearia para duas abas não passarem do
  -- limite ao mesmo tempo.
  perform pg_advisory_xact_lock(hashtext('plan_limits:' || new.barbershop_id::text));

  limits := private.plan_of(new.barbershop_id);
  if limits.id is null then
    raise exception 'Barbearia não encontrada' using errcode = '23503';
  end if;

  if tg_table_name = 'barbers' then
    if not coalesce(new.active, true) then
      return new;
    end if;
    -- Em um UPDATE que já mantém o barbeiro ativo, nada muda na contagem.
    if tg_op = 'UPDATE' and coalesce(old.active, true) and old.barbershop_id = new.barbershop_id then
      return new;
    end if;
    select count(*) into current_count
      from public.barbers
     where barbershop_id = new.barbershop_id and coalesce(active, true) and id <> new.id;
    if limits.max_barbers is not null and current_count >= limits.max_barbers then
      raise exception 'O plano % permite até % barbeiros ativos', limits.label, limits.max_barbers
        using errcode = 'P0001', hint = 'plan_limit';
    end if;

  elsif tg_table_name = 'services' then
    select count(*) into current_count
      from public.services where barbershop_id = new.barbershop_id;
    if limits.max_services is not null and current_count >= limits.max_services then
      raise exception 'O plano % permite até % serviços', limits.label, limits.max_services
        using errcode = 'P0001', hint = 'plan_limit';
    end if;

  elsif tg_table_name = 'products' then
    if not limits.has_products then
      raise exception 'O plano % não inclui a venda de produtos', limits.label
        using errcode = 'P0001', hint = 'plan_limit';
    end if;

  elsif tg_table_name = 'plans' then
    if not limits.has_client_plans then
      raise exception 'O plano % não inclui planos de assinatura para clientes', limits.label
        using errcode = 'P0001', hint = 'plan_limit';
    end if;
  end if;

  return new;
end;
$$;

revoke all on function private.plan_of(uuid) from public, anon, authenticated;
revoke all on function private.enforce_plan_limits() from public, anon, authenticated;

create trigger enforce_plan_limits before insert or update of active, barbershop_id on public.barbers
  for each row execute function private.enforce_plan_limits();
create trigger enforce_plan_limits before insert or update of barbershop_id on public.services
  for each row execute function private.enforce_plan_limits();
create trigger enforce_plan_limits before insert or update of barbershop_id on public.products
  for each row execute function private.enforce_plan_limits();
create trigger enforce_plan_limits before insert or update of barbershop_id on public.plans
  for each row execute function private.enforce_plan_limits();

-- ---------------------------------------------------------------------------
-- 4. Pedidos da loja: sem pagamento simulado
-- ---------------------------------------------------------------------------

drop policy "product_sales: cliente faz pedido para si" on public.product_sales;
create policy "product_sales: cliente faz pedido para si" on public.product_sales
  for insert to authenticated
  with check (
    status = 'pending'
    and payment_method = 'pickup'
    and payment_status = 'pending'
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

alter table public.product_sales
  add constraint product_sales_status_check check (status in ('pending', 'picked_up', 'cancelled')),
  add constraint product_sales_payment_method_check check (payment_method in ('pickup', 'online')),
  add constraint product_sales_payment_status_check check (payment_status in ('pending', 'paid')),
  add constraint product_sales_quantity_check check (quantity > 0);

-- ---------------------------------------------------------------------------
-- 5. Assinaturas de clientes: nome e preço de um plano real da barbearia
-- ---------------------------------------------------------------------------

drop policy "subscriptions: cliente solicita para si" on public.subscriptions;
create policy "subscriptions: cliente solicita para si" on public.subscriptions
  for insert to authenticated
  with check (
    status = 'pending'
    and private.is_my_customer_in_shop(customer_id, barbershop_id)
    and exists (
      select 1 from public.plans p
      where p.barbershop_id = subscriptions.barbershop_id
        and p.name = subscriptions.plan_name
        and p.price = subscriptions.price
        and p.active
    )
  );

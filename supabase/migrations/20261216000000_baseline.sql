-- Baseline: snapshot of the production schema (project "Project Barber Saas")
-- as it was on 2026-12-16, before any versioned migration existed.
--
-- This file documents the starting point. It was generated from the live
-- catalog (pg_catalog / pg_policies). On production it must be marked as
-- already applied instead of being executed:
--
--   supabase migration repair --status applied 20261216000000
--
-- Every later change to the database goes into a new file in this folder.

-- ---------------------------------------------------------------------------
-- Tables
-- ---------------------------------------------------------------------------

create table if not exists public.barbershops (
  id uuid default gen_random_uuid() not null,
  name text default 'not null'::text not null,
  owner_name text,
  email text,
  plan text default 'basic'::text,
  created_at timestamp without time zone default now(),
  user_id uuid,
  slug text,
  phone text,
  commercial_email text
);

create table if not exists public.services (
  id uuid default gen_random_uuid() not null,
  barbershop_id uuid,
  name text default ''::text,
  duration integer,
  price numeric,
  user_id uuid
);

create table if not exists public.barbers (
  id uuid default gen_random_uuid() not null,
  barbershop_id uuid,
  name text not null,
  active boolean default true,
  created_at timestamp with time zone default now(),
  photo_url text,
  full_name text,
  cpf character varying(14),
  birth_date date,
  address text,
  whatsapp character varying(20),
  commission_percentage numeric default 0,
  updated_at timestamp with time zone default timezone('utc'::text, now()),
  phone text,
  email text,
  bio text
);

create table if not exists public.business_hours (
  id uuid default gen_random_uuid() not null,
  barbershop_id uuid,
  day_of_week integer not null,
  is_open boolean default false,
  open_time text default '09:00'::text,
  close_time text default '19:00'::text
);

create table if not exists public.customers (
  id uuid default gen_random_uuid() not null,
  user_id uuid,
  barbershop_id uuid,
  name text not null,
  email text not null,
  whatsapp text,
  created_at timestamp with time zone default now()
);

create table if not exists public.appointments (
  id uuid default gen_random_uuid() not null,
  barbershop_id uuid not null,
  customer_id uuid,
  service_id uuid,
  date date,
  "time" text,
  status text,
  created_at timestamp without time zone,
  customer_name text,
  customer_whatsapp text,
  barber_id uuid
);

create table if not exists public.plans (
  id uuid default gen_random_uuid() not null,
  barbershop_id uuid,
  name text,
  description text,
  price numeric,
  active boolean default true,
  featured boolean default false,
  created_at timestamp with time zone default now()
);

create table if not exists public.plan_services (
  id uuid default gen_random_uuid() not null,
  plan_id uuid,
  service_name text not null,
  benefit_type text not null,
  discount_percent integer,
  created_at timestamp with time zone default now()
);

create table if not exists public.subscriptions (
  id uuid default gen_random_uuid() not null,
  customer_id uuid,
  barbershop_id uuid,
  plan_name text,
  price numeric,
  status text,
  starts_at timestamp with time zone,
  expires_at timestamp with time zone,
  created_at timestamp with time zone default now()
);

create table if not exists public.products (
  id uuid default gen_random_uuid() not null,
  created_at timestamp with time zone default now() not null,
  barbershop_id uuid not null,
  name text not null,
  brand text not null,
  volume_ml integer not null,
  price numeric(10,2) not null,
  description text not null,
  photo_url text not null,
  active boolean default true not null,
  stock integer default 0
);

create table if not exists public.product_sales (
  id uuid default gen_random_uuid() not null,
  created_at timestamp with time zone default now() not null,
  barbershop_id uuid not null,
  customer_id uuid not null,
  product_id uuid not null,
  quantity integer default 1 not null,
  price_at_purchase numeric(10,2) not null,
  status text default 'pending'::text not null,
  payment_method text default 'pickup'::text not null,
  payment_status text default 'pending'::text not null
);

create table if not exists public.evaluations (
  id uuid default gen_random_uuid() not null,
  company_name text,
  owner_name text,
  email text,
  phone text,
  revenue text,
  created_at timestamp with time zone default timezone('utc'::text, now())
);

create table if not exists public.diagnostics (
  id uuid default gen_random_uuid() not null,
  company_name text not null,
  owner_name text not null,
  email text not null,
  phone text not null,
  answers jsonb default '{}'::jsonb not null,
  questions_answered integer default 0,
  total_questions integer default 0,
  created_at timestamp with time zone default now()
);

create table if not exists public.schedule_settings (
  id uuid default gen_random_uuid() not null,
  barbershop_id uuid not null,
  working_days text,
  start_time text,
  end_time text,
  "interval" integer
);

create table if not exists public."customers (consumidor final)" (
  id uuid default gen_random_uuid() not null,
  barbershop_id uuid not null,
  name text,
  whatsapp text,
  email text,
  user_id uuid,
  created_at timestamp with time zone default now()
);

-- ---------------------------------------------------------------------------
-- Primary keys, unique and check constraints
-- ---------------------------------------------------------------------------

alter table public.barbershops add constraint barbershops_pkey primary key (id);
alter table public.services add constraint services_pkey primary key (id);
alter table public.barbers add constraint barbers_pkey primary key (id);
alter table public.business_hours add constraint business_hours_pkey primary key (id);
alter table public.customers add constraint customers_pkey primary key (id);
alter table public.appointments add constraint appointments_pkey primary key (id);
alter table public.plans add constraint plans_pkey primary key (id);
alter table public.plan_services add constraint plan_services_pkey primary key (id);
alter table public.subscriptions add constraint subscriptions_pkey primary key (id);
alter table public.products add constraint products_pkey primary key (id);
alter table public.product_sales add constraint product_sales_pkey primary key (id);
alter table public.evaluations add constraint evaluations_pkey primary key (id);
alter table public.diagnostics add constraint diagnostics_pkey primary key (id);
alter table public.schedule_settings add constraint schedule_settings_pkey primary key (id);
alter table public."customers (consumidor final)" add constraint "customers (consumidor final)_pkey" primary key (id);

alter table public.business_hours add constraint business_hours_barbershop_id_day_of_week_key unique (barbershop_id, day_of_week);
alter table public.business_hours add constraint business_hours_day_of_week_check check (((day_of_week >= 0) and (day_of_week <= 6)));
alter table public.plan_services add constraint plan_services_benefit_type_check check ((benefit_type = any (array['free'::text, 'discount'::text])));
alter table public.plan_services add constraint plan_services_check check ((((benefit_type = 'discount'::text) and ((discount_percent >= 1) and (discount_percent <= 99))) or ((benefit_type = 'free'::text) and (discount_percent is null))));

-- ---------------------------------------------------------------------------
-- Foreign keys
-- ---------------------------------------------------------------------------

alter table public.services add constraint services_barbershop_id_fkey foreign key (barbershop_id) references public.barbershops(id);
alter table public.barbers add constraint barbers_barbershop_id_fkey foreign key (barbershop_id) references public.barbershops(id) on delete cascade;
alter table public.business_hours add constraint business_hours_barbershop_id_fkey foreign key (barbershop_id) references public.barbershops(id) on delete cascade;
alter table public.customers add constraint customers_barbershop_id_fkey foreign key (barbershop_id) references public.barbershops(id) on delete cascade;
alter table public.customers add constraint customers_user_id_fkey foreign key (user_id) references auth.users(id) on delete cascade;
alter table public.appointments add constraint appointments_barbershop_id_fkey foreign key (barbershop_id) references public.barbershops(id);
alter table public.appointments add constraint appointments_barber_id_fkey foreign key (barber_id) references public.barbers(id);
alter table public.appointments add constraint appointments_customer_id_fkey foreign key (customer_id) references public.customers(id) on delete set null;
alter table public.appointments add constraint appointments_service_id_fkey foreign key (service_id) references public.services(id);
alter table public.plan_services add constraint plan_services_plan_id_fkey foreign key (plan_id) references public.plans(id) on delete cascade;
alter table public.subscriptions add constraint subscriptions_customer_id_fkey foreign key (customer_id) references public.customers(id) on delete set null;
alter table public.products add constraint products_barbershop_id_fkey foreign key (barbershop_id) references public.barbershops(id) on delete cascade;
alter table public.product_sales add constraint product_sales_barbershop_id_fkey foreign key (barbershop_id) references public.barbershops(id) on delete cascade;
alter table public.product_sales add constraint product_sales_customer_id_fkey foreign key (customer_id) references public.customers(id) on delete cascade;
alter table public.product_sales add constraint product_sales_product_id_fkey foreign key (product_id) references public.products(id) on delete cascade;
alter table public."customers (consumidor final)" add constraint "customers (consumidor final)_barbershop_id_fkey" foreign key (barbershop_id) references public.barbershops(id);

-- ---------------------------------------------------------------------------
-- Indexes
-- ---------------------------------------------------------------------------

create index if not exists idx_appointments_barbershop on public.appointments using btree (barbershop_id);
create index if not exists idx_appointments_customer on public.appointments using btree (customer_id);
create index if not exists idx_subscriptions_barbershop on public.subscriptions using btree (barbershop_id);
create index if not exists idx_subscriptions_customer on public.subscriptions using btree (customer_id);
create index if not exists idx_customers_barbershop on public.customers using btree (barbershop_id);
create index if not exists idx_customers_user on public.customers using btree (user_id);
create index if not exists idx_products_barbershop on public.products using btree (barbershop_id);
create index if not exists idx_product_sales_barbershop on public.product_sales using btree (barbershop_id);
create index if not exists idx_product_sales_product on public.product_sales using btree (product_id);

-- ---------------------------------------------------------------------------
-- Row level security (state before the rewrite in the next migration)
-- ---------------------------------------------------------------------------

alter table public.barbershops enable row level security;
alter table public.services enable row level security;
alter table public.barbers enable row level security;
alter table public.business_hours enable row level security;
alter table public.customers enable row level security;
alter table public.appointments enable row level security;
alter table public.plans enable row level security;
alter table public.plan_services enable row level security;
alter table public.subscriptions enable row level security;
alter table public.products enable row level security;
alter table public.product_sales enable row level security;
alter table public.evaluations enable row level security;
alter table public.diagnostics enable row level security;
alter table public.schedule_settings enable row level security;
alter table public."customers (consumidor final)" enable row level security;

create policy "public select barbershops" on public.barbershops for select to public using (true);
create policy "owner insert barbershops" on public.barbershops for insert to public with check ((user_id = auth.uid()));
create policy "owner update barbershops" on public.barbershops for update to public using ((user_id = auth.uid()));
create policy "owner delete barbershops" on public.barbershops for delete to public using ((user_id = auth.uid()));

create policy "public select services" on public.services for select to public using (true);
create policy "owner insert services" on public.services for insert to public with check ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));
create policy "owner update services" on public.services for update to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));
create policy "owner delete services" on public.services for delete to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));

create policy "public select barbers" on public.barbers for select to public using (true);
create policy "owner insert barbers" on public.barbers for insert to public with check ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));
create policy "owner update barbers" on public.barbers for update to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));
create policy "owner delete barbers" on public.barbers for delete to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));

create policy "public select business_hours" on public.business_hours for select to public using (true);
create policy "owner insert business_hours" on public.business_hours for insert to public with check ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));
create policy "owner update business_hours" on public.business_hours for update to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));
create policy "owner delete business_hours" on public.business_hours for delete to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));

create policy "customer select own" on public.customers for select to public using ((user_id = auth.uid()));
create policy "customer insert own" on public.customers for insert to public with check ((user_id = auth.uid()));
create policy "customer update own" on public.customers for update to public using ((user_id = auth.uid())) with check ((user_id = auth.uid()));
create policy "owner select customers" on public.customers for select to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));
create policy "owner update customers" on public.customers for update to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));

create policy "Permitir leitura de agendamentos" on public.appointments for select to public using (true);
create policy "owner select appointments" on public.appointments for select to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));
create policy "Permitir inserção de agendamentos" on public.appointments for insert to public with check (true);
create policy "authenticated insert appointments" on public.appointments for insert to public with check ((auth.uid() is not null));
create policy "Permitir atualização de agendamentos" on public.appointments for update to public using (true);
create policy "owner update appointments" on public.appointments for update to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));
create policy "owner delete appointments" on public.appointments for delete to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));

create policy "public select plans" on public.plans for select to public using (true);
create policy "owner insert plans" on public.plans for insert to public with check ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));
create policy "owner update plans" on public.plans for update to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));
create policy "owner delete plans" on public.plans for delete to public using ((barbershop_id in (select barbershops.id from public.barbershops where (barbershops.user_id = auth.uid()))));

create policy "public select plan_services" on public.plan_services for select to public using (true);
create policy "owner insert plan_services" on public.plan_services for insert to public with check ((plan_id in (select p.id from (public.plans p join public.barbershops b on ((b.id = p.barbershop_id))) where (b.user_id = auth.uid()))));
create policy "owner delete plan_services" on public.plan_services for delete to public using ((plan_id in (select p.id from (public.plans p join public.barbershops b on ((b.id = p.barbershop_id))) where (b.user_id = auth.uid()))));

create policy "Permitir leitura de assinaturas" on public.subscriptions for select to public using (true);
create policy "Clientes podem assinar planos" on public.subscriptions for insert to public with check (true);
create policy "Allow authenticated users to insert their own subscriptions" on public.subscriptions for insert to authenticated with check ((auth.uid() = (select customers.user_id from public.customers where (customers.id = subscriptions.customer_id))));

create policy "Allow public read products" on public.products for select to public using (true);
create policy "Permitir controle de produtos para o dono da barbearia" on public.products for all to public using ((auth.uid() in (select barbershops.user_id from public.barbershops where (barbershops.id = products.barbershop_id))));
create policy "Owners can manage products" on public.products for all to authenticated using ((exists (select 1 from public.barbershops where ((barbershops.id = products.barbershop_id) and (barbershops.user_id = auth.uid()))))) with check ((exists (select 1 from public.barbershops where ((barbershops.id = products.barbershop_id) and (barbershops.user_id = auth.uid())))));

create policy "Permitir leitura de vendas para clientes e donos" on public.product_sales for select to public using (((auth.uid() in (select customers.user_id from public.customers where (customers.id = product_sales.customer_id))) or (auth.uid() in (select barbershops.user_id from public.barbershops where (barbershops.id = product_sales.barbershop_id)))));
create policy "Customers can view their own product_sales" on public.product_sales for select to authenticated using ((auth.uid() = (select customers.user_id from public.customers where (customers.id = product_sales.customer_id))));
create policy "Allow public insert product_sales" on public.product_sales for insert to public with check (true);
create policy "Permitir clientes inserirem pedidos de compra" on public.product_sales for insert to public with check ((auth.uid() in (select customers.user_id from public.customers where (customers.id = product_sales.customer_id))));
create policy "Permitir controle de vendas para o dono da barbearia" on public.product_sales for all to public using ((auth.uid() in (select barbershops.user_id from public.barbershops where (barbershops.id = product_sales.barbershop_id))));
create policy "Owners can manage product_sales" on public.product_sales for all to authenticated using ((exists (select 1 from public.barbershops where ((barbershops.id = product_sales.barbershop_id) and (barbershops.user_id = auth.uid()))))) with check ((exists (select 1 from public.barbershops where ((barbershops.id = product_sales.barbershop_id) and (barbershops.user_id = auth.uid())))));

create policy "Allow public insert" on public.evaluations for insert to public with check (true);
create policy "Permitir inserções públicas em diagnostics" on public.diagnostics for insert to public with check (true);

-- ---------------------------------------------------------------------------
-- Storage (bucket "barbers")
-- ---------------------------------------------------------------------------

insert into storage.buckets (id, name, public) values ('barbers', 'barbers', true) on conflict (id) do nothing;

create policy "Acesso Publico Leitura" on storage.objects for select to public using ((bucket_id = 'barbers'::text));
create policy "Fotos de barbeiros publicas" on storage.objects for select to public using ((bucket_id = 'barbers'::text));
create policy "Permitir Uploads Autenticados" on storage.objects for insert to authenticated with check ((bucket_id = 'barbers'::text));
create policy "Permitir Updates Autenticados" on storage.objects for update to authenticated using ((bucket_id = 'barbers'::text));
create policy "Permitir Deletes Autenticados" on storage.objects for delete to authenticated using ((bucket_id = 'barbers'::text));
create policy "Dono pode gerenciar fotos de barbeiros" on storage.objects for all to authenticated using ((bucket_id = 'barbers'::text));

create extension if not exists btree_gist with schema extensions;
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;

create table public.businesses (
  id uuid primary key default gen_random_uuid(),
  name text not null check (length(name) between 2 and 100),
  slug text not null unique check (slug ~ '^[a-z0-9-]{3,50}$'),
  timezone text not null default 'America/Sao_Paulo',
  created_at timestamptz not null default now(), updated_at timestamptz not null default now());

create table public.business_members (
  business_id uuid not null references public.businesses,
  user_id uuid not null references auth.users,
  role text not null check (role in ('admin','professional')),
  active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  primary key (business_id, user_id));

create table public.professionals (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses,
  user_id uuid,
  name text not null check (length(name) between 2 and 100),
  active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (business_id, id), unique (business_id, user_id),
  foreign key (business_id, user_id) references public.business_members);

create table public.services (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses,
  name text not null check (length(name) between 2 and 100),
  duration_min int not null check (duration_min between 5 and 480),
  price_cents int not null check (price_cents >= 0),
  active boolean not null default true,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (business_id, id));

create table public.professional_services (
  business_id uuid not null, professional_id uuid not null, service_id uuid not null,
  primary key (professional_id, service_id),
  foreign key (business_id, professional_id) references public.professionals (business_id, id) on delete cascade,
  foreign key (business_id, service_id) references public.services (business_id, id) on delete cascade);

create table public.customers (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses,
  user_id uuid references auth.users,
  name text not null check (length(name) between 2 and 100),
  phone text check (length(phone) <= 20),
  email text check (length(email) <= 200),
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (business_id, id));

create table public.working_hours (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses,
  professional_id uuid,
  weekday int not null check (weekday between 0 and 6),
  start_time time not null, end_time time not null check (end_time > start_time),
  foreign key (business_id, professional_id) references public.professionals (business_id, id));

create table public.blocked_times (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses,
  professional_id uuid,
  period tstzrange not null check (not isempty(period)),
  foreign key (business_id, professional_id) references public.professionals (business_id, id));

create table public.appointments (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.businesses,
  professional_id uuid not null, service_id uuid not null, customer_id uuid not null,
  period tstzrange not null check (not isempty(period)),
  price_cents int not null, 
  status text not null default 'confirmed' check (status in ('confirmed','completed','no_show','cancelled')),
  idempotency_key uuid not null,
  created_at timestamptz not null default now(), updated_at timestamptz not null default now(),
  unique (business_id, idempotency_key),
  foreign key (business_id, professional_id) references public.professionals (business_id, id),
  foreign key (business_id, service_id) references public.services (business_id, id),
  foreign key (business_id, customer_id) references public.customers (business_id, id),
  constraint sem_sobreposicao exclude using gist (professional_id with =, period with &&)
    where (status <> 'cancelled'));

create index on public.appointments (business_id, lower(period));
create index on public.business_members (user_id);
create index on public.customers (user_id);

create function private.touch() returns trigger language plpgsql set search_path = '' as
$$ begin new.updated_at = now(); return new; end $$;
do $$ declare t text; begin
  foreach t in array array['businesses','business_members','professionals','services','customers','appointments'] loop
    execute format('create trigger touch before update on public.%I for each row execute function private.touch()', t);
  end loop;
end $$;

-- Funções de autorização: admin só vale com MFA (aal2)
create function private.has_role(b uuid, r text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.business_members m
    where m.business_id = b and m.user_id = (select auth.uid()) and m.active and m.role = r
      and (r <> 'admin' or coalesce((select auth.jwt())->>'aal','') = 'aal2'))
$$;
create function private.is_member(b uuid) returns boolean
language sql stable security definer set search_path = '' as
$$ select private.has_role(b,'admin') or private.has_role(b,'professional') $$;
create function private.is_my_professional(b uuid, p uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select private.has_role(b,'professional') and exists (select 1 from public.professionals
    where business_id = b and id = p and user_id = (select auth.uid()) and active)
$$;
create function private.is_my_customer(b uuid, c uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.customers
    where business_id = b and id = c and user_id = (select auth.uid()))
$$;

-- RLS e privilégios mínimos
do $$ declare t text; begin
  foreach t in array array['businesses','business_members','professionals','services',
    'professional_services','customers','working_hours','blocked_times','appointments'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
  end loop;
  foreach t in array array['professionals','services','professional_services','working_hours','blocked_times'] loop
    execute format('create policy membro_le on public.%I for select to authenticated using (private.is_member(business_id))', t);
    execute format('create policy admin_cria on public.%I for insert to authenticated with check (private.has_role(business_id,''admin''))', t);
    execute format('create policy admin_altera on public.%I for update to authenticated using (private.has_role(business_id,''admin'')) with check (private.has_role(business_id,''admin''))', t);
    execute format('create policy admin_apaga on public.%I for delete to authenticated using (private.has_role(business_id,''admin''))', t);
    execute format('grant insert, delete on public.%I to authenticated', t);
  end loop;
end $$;

-- business_id fica fora dos UPDATEs: registro não muda de empresa
grant update (name, user_id, active) on public.professionals to authenticated;
grant update (name, duration_min, price_cents, active) on public.services to authenticated;
grant update (weekday, start_time, end_time) on public.working_hours to authenticated;
grant update (period) on public.blocked_times to authenticated;
grant update (name, timezone) on public.businesses to authenticated;

create policy membro_le on public.businesses for select to authenticated using (private.is_member(id));
create policy admin_altera on public.businesses for update to authenticated
  using (private.has_role(id,'admin')) with check (private.has_role(id,'admin'));

create policy proprio_ou_admin on public.business_members for select to authenticated
  using (user_id = (select auth.uid()) or private.has_role(business_id,'admin'));

create policy admin_tudo on public.customers for all to authenticated
  using (private.has_role(business_id,'admin')) with check (private.has_role(business_id,'admin'));
create policy cliente_le on public.customers for select to authenticated
  using (user_id = (select auth.uid()));
grant insert (business_id, name, phone, email), update (name, phone, email), delete
  on public.customers to authenticated;

create policy le_agendamento on public.appointments for select to authenticated using (
  private.has_role(business_id,'admin')
  or private.is_my_professional(business_id, professional_id)
  or private.is_my_customer(business_id, customer_id));

-- Única porta de escrita em appointments
create function public.book_appointment(p_business uuid, p_professional uuid, p_service uuid,
  p_customer uuid, p_start timestamptz, p_key uuid) returns uuid
language plpgsql security definer set search_path = '' as $$
declare s public.services; a public.appointments; tz text; fim timestamptz; li timestamp; lf timestamp;
  r tstzrange; novo uuid;
begin
  if not (private.has_role(p_business,'admin') or private.is_my_professional(p_business,p_professional)) then
    raise exception 'acesso negado' using errcode = '42501';
  end if;
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_business::text, 0));
  select * into a from public.appointments where business_id = p_business and idempotency_key = p_key;
  if found then
    if a.professional_id = p_professional and a.service_id = p_service
       and a.customer_id = p_customer and lower(a.period) = p_start then return a.id; end if;
    raise exception 'chave de idempotencia reutilizada';
  end if;
  select sv.* into s from public.services sv
    join public.professional_services ps on ps.service_id = sv.id and ps.professional_id = p_professional
    join public.professionals p on p.id = ps.professional_id and p.active
    where sv.id = p_service and sv.business_id = p_business and sv.active;
  if not found then raise exception 'servico indisponivel'; end if;
  if p_start is null or p_start <= now() then raise exception 'horario invalido'; end if;
  fim := p_start + pg_catalog.make_interval(mins => s.duration_min);
  r := pg_catalog.tstzrange(p_start, fim);
  select timezone into tz from public.businesses where id = p_business;
  li := p_start at time zone tz; lf := fim at time zone tz;
  if li::date <> lf::date or not exists (select 1 from public.working_hours w
      where w.business_id = p_business and (w.professional_id is null or w.professional_id = p_professional)
        and w.weekday = extract(dow from li) and li::time >= w.start_time and lf::time <= w.end_time) then
    raise exception 'fora do horario de funcionamento';
  end if;
  if exists (select 1 from public.blocked_times x where x.business_id = p_business
      and (x.professional_id is null or x.professional_id = p_professional) and x.period && r) then
    raise exception 'horario bloqueado';
  end if;
  insert into public.appointments (business_id, professional_id, service_id, customer_id, period, price_cents, idempotency_key)
  values (p_business, p_professional, p_service, p_customer, r, s.price_cents, p_key) returning id into novo;
  return novo;
end $$;

create function public.set_appointment_status(p_id uuid, p_status text) returns void
language plpgsql security definer set search_path = '' as $$
begin
  update public.appointments set status = p_status
   where id = p_id and status = 'confirmed' and p_status in ('completed','no_show','cancelled')
     and (p_status = 'cancelled' or lower(period) <= now())
     and (private.has_role(business_id,'admin') or private.is_my_professional(business_id, professional_id));
  if not found then raise exception 'operacao nao permitida' using errcode = '42501'; end if;
end $$;

-- Profissional recebe só nome e telefone dos próprios clientes
create function public.my_customers(p_business uuid) returns table (id uuid, name text, phone text)
language sql stable security definer set search_path = '' as $$
  select distinct c.id, c.name, c.phone from public.customers c
  join public.appointments a on a.customer_id = c.id and a.business_id = c.business_id
  where c.business_id = p_business and private.is_my_professional(p_business, a.professional_id)
$$;

revoke execute on all functions in schema private from public, anon;
grant execute on all functions in schema private to authenticated;
revoke execute on function public.book_appointment, public.set_appointment_status, public.my_customers from public, anon;
grant execute on function public.book_appointment, public.set_appointment_status, public.my_customers to authenticated;

-- A1: bloqueio e reserva disputam o mesmo lock
create function private.lock_bloqueio() returns trigger language plpgsql set search_path = '' as
$$ begin perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(new.business_id::text, 0)); return new; end $$;
create trigger lock_bloqueio before insert or update on public.blocked_times
  for each row execute function private.lock_bloqueio();

-- A3: recusa fuso inexistente
create function private.valida_fuso() returns trigger language plpgsql set search_path = '' as
$$ begin
  if not exists (select 1 from pg_catalog.pg_timezone_names where name = new.timezone) then
    raise exception 'fuso invalido' using errcode = '22023';
  end if;
  return new;
end $$;
create trigger valida_fuso before insert or update of timezone on public.businesses
  for each row execute function private.valida_fuso();

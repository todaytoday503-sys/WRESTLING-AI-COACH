-- WAC cloud identity foundation
-- Target: Supabase-managed PostgreSQL with Supabase Auth.
-- Apply only in a new development Supabase project after reviewing this migration.
-- This migration does NOT migrate or modify the existing on-device SQLite database.

begin;

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.coach_accounts (
  id uuid primary key default gen_random_uuid(),
  owner_user_id uuid not null unique references auth.users(id) on delete cascade,
  account_status text not null default 'active'
    check (account_status in ('active', 'suspended')),
  created_at timestamptz not null default now()
);

create table if not exists public.plans (
  id uuid primary key default gen_random_uuid(),
  plan_code text not null unique,
  display_name text not null,
  is_paid boolean not null default false,
  entitlements jsonb not null default '{}'::jsonb,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.admin_roles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  role text not null check (role in ('owner', 'admin', 'support')),
  granted_by uuid references auth.users(id),
  granted_at timestamptz not null default now()
);

create table if not exists public.subscriptions (
  id uuid primary key default gen_random_uuid(),
  coach_account_id uuid not null references public.coach_accounts(id) on delete cascade,
  plan_id uuid not null references public.plans(id),
  subscription_status text not null default 'active'
    check (subscription_status in ('active', 'expired', 'cancelled')),
  starts_at timestamptz not null default now(),
  ends_at timestamptz,
  assigned_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  check (ends_at is null or ends_at > starts_at)
);

create index if not exists subscriptions_account_dates_idx
  on public.subscriptions(coach_account_id, starts_at desc, ends_at);

create table if not exists public.admin_audit_log (
  id bigint generated always as identity primary key,
  actor_user_id uuid references auth.users(id),
  action text not null,
  target_coach_account_id uuid references public.coach_accounts(id),
  reason text,
  metadata jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index if not exists admin_audit_log_target_created_idx
  on public.admin_audit_log(target_coach_account_id, created_at desc);

-- Privileged role check is evaluated on the server and cannot be set by a coach profile.
create or replace function public.is_wac_admin()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.admin_roles
    where user_id = auth.uid()
      and role in ('owner', 'admin', 'support')
  );
$$;

revoke all on function public.is_wac_admin() from public;
grant execute on function public.is_wac_admin() to authenticated;

-- New registrations activate automatically and receive the default free plan.
create or replace function public.handle_wac_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  new_account_id uuid;
  free_plan_id uuid;
begin
  insert into public.profiles(user_id, display_name)
  values (
    new.id,
    coalesce(new.raw_user_meta_data ->> 'display_name', '')
  )
  on conflict (user_id) do nothing;

  insert into public.coach_accounts(owner_user_id, account_status)
  values (new.id, 'active')
  on conflict (owner_user_id) do nothing
  returning id into new_account_id;

  if new_account_id is null then
    select id into new_account_id
    from public.coach_accounts
    where owner_user_id = new.id;
  end if;

  select id into free_plan_id
  from public.plans
  where plan_code = 'free' and is_active = true
  limit 1;

  if free_plan_id is not null then
    insert into public.subscriptions(
      coach_account_id, plan_id, subscription_status, starts_at
    )
    values (new_account_id, free_plan_id, 'active', now())
    on conflict do nothing;
  end if;

  return new;
end;
$$;

drop trigger if exists on_wac_auth_user_created on auth.users;
create trigger on_wac_auth_user_created
  after insert on auth.users
  for each row execute procedure public.handle_wac_new_user();

insert into public.plans(plan_code, display_name, is_paid, entitlements)
values ('free', 'Free', false, '{"core_roster": true, "basic_assessments": true}'::jsonb)
on conflict (plan_code) do nothing;

alter table public.profiles enable row level security;
alter table public.coach_accounts enable row level security;
alter table public.plans enable row level security;
alter table public.admin_roles enable row level security;
alter table public.subscriptions enable row level security;
alter table public.admin_audit_log enable row level security;

-- Profiles: coaches can read/update only their own profile.
drop policy if exists profiles_select_owner_or_admin on public.profiles;
create policy profiles_select_owner_or_admin on public.profiles
  for select to authenticated
  using (user_id = auth.uid() or public.is_wac_admin());

drop policy if exists profiles_update_owner on public.profiles;
create policy profiles_update_owner on public.profiles
  for update to authenticated
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

-- Coach account: owner can read their own status; only admins manage account status.
drop policy if exists coach_accounts_select_owner_or_admin on public.coach_accounts;
create policy coach_accounts_select_owner_or_admin on public.coach_accounts
  for select to authenticated
  using (owner_user_id = auth.uid() or public.is_wac_admin());

drop policy if exists coach_accounts_admin_manage on public.coach_accounts;
create policy coach_accounts_admin_manage on public.coach_accounts
  for all to authenticated
  using (public.is_wac_admin())
  with check (public.is_wac_admin());

-- Plans are visible to authenticated users only when active; admins can manage all.
drop policy if exists plans_select_active_or_admin on public.plans;
create policy plans_select_active_or_admin on public.plans
  for select to authenticated
  using (is_active = true or public.is_wac_admin());

drop policy if exists plans_admin_manage on public.plans;
create policy plans_admin_manage on public.plans
  for all to authenticated
  using (public.is_wac_admin())
  with check (public.is_wac_admin());

-- A coach can read their own subscription; all writes are administrative.
drop policy if exists subscriptions_select_owner_or_admin on public.subscriptions;
create policy subscriptions_select_owner_or_admin on public.subscriptions
  for select to authenticated
  using (
    public.is_wac_admin()
    or exists (
      select 1 from public.coach_accounts ca
      where ca.id = coach_account_id and ca.owner_user_id = auth.uid()
    )
  );

drop policy if exists subscriptions_admin_manage on public.subscriptions;
create policy subscriptions_admin_manage on public.subscriptions
  for all to authenticated
  using (public.is_wac_admin())
  with check (public.is_wac_admin());

-- Admin role assignments are not writable through client policies.
drop policy if exists admin_roles_select_admin on public.admin_roles;
create policy admin_roles_select_admin on public.admin_roles
  for select to authenticated
  using (public.is_wac_admin());

-- Audit log is readable by admins; writes must go through trusted server-side functions.
drop policy if exists admin_audit_select_admin on public.admin_audit_log;
create policy admin_audit_select_admin on public.admin_audit_log
  for select to authenticated
  using (public.is_wac_admin());

commit;

-- Bootstrap note:
-- Grant the first owner role manually from the Supabase SQL editor after verifying
-- the intended administrator auth.users UUID. Never expose service-role credentials
-- in either mobile application or source control.

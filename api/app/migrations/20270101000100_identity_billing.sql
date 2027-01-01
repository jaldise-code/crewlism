-- Identity, tenancy, plans and billing.
create schema if not exists private;
create schema if not exists extensions;
create extension if not exists vector with schema extensions;
create extension if not exists pgcrypto with schema extensions;

create function private.touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin new.updated_at = now(); return new; end $$;

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text not null,
  full_name text not null default '',
  avatar_url text,
  is_platform_admin boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create function private.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.profiles (id, email, full_name)
  values (new.id, coalesce(new.email, ''),
          left(coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name', ''), 120))
  on conflict (id) do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function private.handle_new_user();

create function private.sync_user_email() returns trigger
language plpgsql security definer set search_path = '' as $$
begin update public.profiles set email = coalesce(new.email, '') where id = new.id; return new; end $$;
create trigger on_auth_user_email after update of email on auth.users
  for each row execute function private.sync_user_email();

create table public.roles (
  key text primary key,
  name text not null,
  description text not null,
  rank int not null,
  permissions text[] not null
);
insert into public.roles (key, name, description, rank, permissions) values
 ('owner','Owner','Full control, including billing and deleting the workspace.',40,
  array['org.manage','org.delete','members.manage','billing.manage','employees.manage','knowledge.manage','credentials.manage','integrations.manage','deployments.manage','conversations.manage','developer.manage','automations.manage','audit.read']),
 ('admin','Admin','Runs the workspace day to day, including billing and members.',30,
  array['org.manage','members.manage','billing.manage','employees.manage','knowledge.manage','credentials.manage','integrations.manage','deployments.manage','conversations.manage','developer.manage','automations.manage','audit.read']),
 ('developer','Developer','Builds and deploys AI employees. No billing or member access.',20,
  array['employees.manage','knowledge.manage','credentials.manage','integrations.manage','deployments.manage','conversations.manage','developer.manage','automations.manage']),
 ('member','Member','Handles customer conversations and views the workspace.',10,
  array['conversations.manage']);

create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 2 and 80),
  slug text not null unique check (slug ~ '^[a-z0-9](?:[a-z0-9-]{1,46}[a-z0-9])$'),
  website text,
  industry text,
  timezone text not null default 'UTC',
  retention_days int check (retention_days between 7 and 3650),
  status text not null default 'active' check (status in ('active','suspended')),
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.organization_members (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  role text not null references public.roles(key),
  created_at timestamptz not null default now(),
  primary key (organization_id, user_id)
);
create index organization_members_user_idx on public.organization_members(user_id);

-- A workspace must always keep at least one owner (unless the workspace itself is being deleted).
create function private.guard_last_owner() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if old.role = 'owner' and (tg_op = 'DELETE' or new.role <> 'owner') then
    perform 1 from public.organizations where id = old.organization_id for update;
    if found and not exists (select 1 from public.organization_members
        where organization_id = old.organization_id and role = 'owner' and user_id <> old.user_id) then
      raise exception 'last_owner' using errcode = 'P0001';
    end if;
  end if;
  return case when tg_op = 'DELETE' then old else new end;
end $$;
create trigger guard_last_owner before update or delete on public.organization_members
  for each row execute function private.guard_last_owner();

create table public.invitations (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  email text not null check (email = lower(email)),
  role text not null references public.roles(key) check (role <> 'owner'),
  token_hash text not null unique,
  invited_by uuid references public.profiles(id) on delete set null,
  expires_at timestamptz not null default now() + interval '7 days',
  accepted_at timestamptz,
  revoked_at timestamptz,
  created_at timestamptz not null default now()
);
create unique index invitations_open_idx on public.invitations(organization_id, email)
  where accepted_at is null and revoked_at is null;

-- Billing catalogue. Prices are configuration: edit rows, never application code.
create table public.plans (
  key text primary key,
  name text not null,
  tagline text not null default '',
  badge text,
  price_monthly_cents int not null default 0 check (price_monthly_cents >= 0),
  price_annual_cents int not null default 0 check (price_annual_cents >= 0),
  currency text not null default 'usd',
  provider_price_monthly text,
  provider_price_annual text,
  trial_days int not null default 0,
  managed_infrastructure boolean not null default false,
  ai_mode text not null check (ai_mode in ('byok','platform','self_hosted')),
  entitlements jsonb not null default '{}',
  highlights text[] not null default '{}',
  is_public boolean not null default true,
  is_selectable boolean not null default true,
  sort_order int not null default 0
);

-- entitlements: number = limit, null = unlimited, boolean = capability
insert into public.plans (key,name,tagline,badge,price_monthly_cents,price_annual_cents,managed_infrastructure,ai_mode,entitlements,highlights,is_public,is_selectable,sort_order) values
 ('self_hosted','Open-Source Self-Hosted','Full runtime and SDKs on your own servers with your own AI provider keys.','Docker',0,0,false,'self_hosted','{}',
  array['Agent runtime and SDKs','Bring your own AI provider keys','No mandatory platform subscription'],true,false,10),
 ('free','Free','Build and test one AI employee with your own provider key.',null,0,0,false,'byok',
  '{"ai_employees":1,"team_members":2,"knowledge_sources":5,"knowledge_storage_mb":25,"conversations":100,"platform_ai_messages":0,"voice_minutes":0,"integrations":1,"deployments":1,"api_access":true,"automations":true,"dedicated_runtime":false}',
  array['1 AI employee','100 conversations a month','Your own AI provider key'],false,true,20),
 ('managed_byok','Managed Cloud (BYOK)','Managed deployment and hosting. You pay AI providers directly.','Your AI keys',4900,47040,true,'byok',
  '{"ai_employees":3,"team_members":10,"knowledge_sources":100,"knowledge_storage_mb":2048,"conversations":null,"platform_ai_messages":0,"voice_minutes":0,"integrations":10,"deployments":10,"api_access":true,"automations":true,"dedicated_runtime":true}',
  array['Managed hosting and updates','Connect OpenAI, Anthropic, or open-weight','Up to 3 AI employees included'],true,true,30),
 ('managed_platform','Managed Cloud (Platform AI)','Turnkey hosting, platform-managed AI models, and bundled monthly allowances.','All-Inclusive',12900,123840,true,'platform',
  '{"ai_employees":5,"team_members":25,"knowledge_sources":250,"knowledge_storage_mb":5120,"conversations":5000,"platform_ai_messages":25000,"voice_minutes":120,"integrations":20,"deployments":25,"api_access":true,"automations":true,"dedicated_runtime":true}',
  array['5 AI employees and 5,000 conversations a month','25,000 platform AI messages a month','No external AI billing required'],true,true,40);

create table public.subscriptions (
  organization_id uuid primary key references public.organizations(id) on delete cascade,
  plan_key text not null references public.plans(key),
  status text not null default 'active'
    check (status in ('active','trialing','past_due','unpaid','canceled','incomplete','incomplete_expired','paused')),
  billing_interval text not null default 'month' check (billing_interval in ('month','year')),
  provider text not null default 'none',
  provider_customer_id text unique,
  provider_subscription_id text unique,
  provider_updated_at timestamptz,
  current_period_start timestamptz not null default date_trunc('month', now()),
  current_period_end timestamptz not null default date_trunc('month', now()) + interval '1 month',
  cancel_at_period_end boolean not null default false,
  trial_ends_at timestamptz,
  alert_threshold_pct int not null default 80 check (alert_threshold_pct between 10 and 100),
  conversation_cap int check (conversation_cap >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index subscriptions_plan_idx on public.subscriptions(plan_key);

create table public.entitlements (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  key text not null,
  enabled boolean not null default true,
  limit_value bigint,               -- null while enabled = unlimited
  source text not null default 'plan' check (source in ('plan','override')),
  updated_at timestamptz not null default now(),
  primary key (organization_id, key)
);

-- Rewrites plan-sourced entitlements. Manual overrides survive.
create function private.sync_entitlements(p_org uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare v_plan text;
begin
  select case when status in ('active','trialing','past_due') then plan_key else 'free' end
    into v_plan from public.subscriptions where organization_id = p_org;
  if v_plan is null then return; end if;
  insert into public.entitlements (organization_id, key, enabled, limit_value)
  select p_org, e.key,
         case jsonb_typeof(e.value) when 'boolean' then (e.value)::boolean when 'number' then (e.value)::text::bigint > 0 else true end,
         case jsonb_typeof(e.value) when 'number' then (e.value)::text::bigint end
  from public.plans p, jsonb_each(p.entitlements) e where p.key = v_plan
  on conflict (organization_id, key) do update
    set enabled = excluded.enabled, limit_value = excluded.limit_value, updated_at = now()
    where public.entitlements.source = 'plan';
end $$;

create function private.on_subscription_change() returns trigger
language plpgsql security definer set search_path = '' as $$
begin perform private.sync_entitlements(new.organization_id); return null; end $$;
create trigger subscription_entitlements after insert or update of plan_key, status on public.subscriptions
  for each row execute function private.on_subscription_change();

create table public.billing_events (
  id uuid primary key default gen_random_uuid(),
  provider text not null,
  provider_event_id text not null,
  type text not null,
  organization_id uuid references public.organizations(id) on delete set null,
  status text not null default 'received' check (status in ('received','processed','ignored','failed')),
  error text,
  payload jsonb not null default '{}',
  received_at timestamptz not null default now(),
  processed_at timestamptz,
  unique (provider, provider_event_id)
);
create index billing_events_org_idx on public.billing_events(organization_id, received_at desc);

create table public.invoices (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  provider_invoice_id text not null unique,
  number text,
  status text not null,
  amount_cents int not null,
  currency text not null,
  hosted_url text,
  issued_at timestamptz not null,
  created_at timestamptz not null default now()
);
create index invoices_org_idx on public.invoices(organization_id, issued_at desc);

create trigger touch before update on public.profiles for each row execute function private.touch_updated_at();
create trigger touch before update on public.organizations for each row execute function private.touch_updated_at();
create trigger touch before update on public.subscriptions for each row execute function private.touch_updated_at();

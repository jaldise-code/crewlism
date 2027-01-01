-- Jobs, infrastructure, notifications, developer access, automations and audit.

create table public.jobs (
  id bigint generated always as identity primary key,
  organization_id uuid references public.organizations(id) on delete cascade,
  kind text not null,
  payload jsonb not null default '{}',
  dedupe_key text,
  status text not null default 'queued' check (status in ('queued','running','done','failed')),
  attempts int not null default 0,
  max_attempts int not null default 5,
  run_at timestamptz not null default now(),
  locked_at timestamptz,
  last_error text,
  created_at timestamptz not null default now(),
  finished_at timestamptz
);
create index jobs_ready_idx on public.jobs(run_at) where status = 'queued';
create unique index jobs_dedupe_idx on public.jobs(dedupe_key) where status in ('queued','running') and dedupe_key is not null;

create table public.runtime_instances (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete restrict,
  provider text not null,
  provider_ref text,
  region text,
  size text,
  ip_address text,
  hostname text,
  state text not null default 'requested' check (state in
    ('requested','creating','booting','configuring','active','unhealthy','suspended','failed','deprovisioning','deleted')),
  attempts int not null default 0,
  last_error text,
  agent_token_hash text,
  agent_token_ciphertext text,
  version text,
  health jsonb not null default '{}',
  last_heartbeat_at timestamptz,
  last_backup_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
-- One managed customer = one live runtime.
create unique index runtime_instances_live_idx on public.runtime_instances(organization_id) where state <> 'deleted';

create table public.runtime_events (
  id bigint generated always as identity primary key,
  instance_id uuid not null references public.runtime_instances(id) on delete cascade,
  from_state text,
  to_state text not null,
  detail text,
  created_at timestamptz not null default now()
);
create index runtime_events_instance_idx on public.runtime_events(instance_id, id desc);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  category text not null check (category in ('conversations','escalations','deployments','billing','usage','infrastructure','knowledge')),
  title text not null,
  body text not null default '',
  link text,
  read_at timestamptz,
  created_at timestamptz not null default now()
);
create index notifications_user_idx on public.notifications(user_id, organization_id, created_at desc);

create table public.notification_preferences (
  user_id uuid not null references public.profiles(id) on delete cascade,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  category text not null check (category in ('conversations','escalations','deployments','billing','usage','infrastructure','knowledge')),
  in_app boolean not null default true,
  push boolean not null default true,
  primary key (user_id, organization_id, category)
);

create table public.device_tokens (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete cascade,
  token text not null unique,
  platform text not null check (platform in ('web','android','ios')),
  user_agent text,
  last_seen_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);
create index device_tokens_user_idx on public.device_tokens(user_id);

create table public.api_keys (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  name text not null,
  prefix text not null,
  key_hash text not null unique,
  scopes text[] not null default '{chat}',
  last_used_at timestamptz,
  expires_at timestamptz,
  revoked_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now()
);
create index api_keys_org_idx on public.api_keys(organization_id);

create table public.webhook_endpoints (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  url text not null,
  events text[] not null,
  secret_ciphertext text not null,
  key_version int not null default 1,
  enabled boolean not null default true,
  created_at timestamptz not null default now()
);
create index webhook_endpoints_org_idx on public.webhook_endpoints(organization_id);

create table public.webhook_deliveries (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  endpoint_id uuid not null references public.webhook_endpoints(id) on delete cascade,
  event text not null,
  payload jsonb not null,
  status text not null default 'pending' check (status in ('pending','delivered','failed')),
  response_status int,
  attempts int not null default 0,
  created_at timestamptz not null default now(),
  delivered_at timestamptz
);
create index webhook_deliveries_endpoint_idx on public.webhook_deliveries(endpoint_id, created_at desc);

create table public.automations (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  name text not null,
  trigger_event text not null,
  condition jsonb not null default '{}',      -- {"contains": "refund"}
  action text not null check (action in ('notify_role','escalate')),
  action_config jsonb not null default '{}',  -- {"role": "admin"}
  enabled boolean not null default true,
  run_count int not null default 0,
  last_run_at timestamptz,
  created_at timestamptz not null default now()
);
create index automations_org_idx on public.automations(organization_id, trigger_event) where enabled;

create table public.audit_logs (
  id bigint generated always as identity primary key,
  organization_id uuid references public.organizations(id) on delete set null,
  actor_id uuid references public.profiles(id) on delete set null,
  actor_type text not null default 'user' check (actor_type in ('user','api_key','system','admin')),
  action text not null,
  target_type text,
  target_id text,
  detail jsonb not null default '{}',
  created_at timestamptz not null default now()
);
create index audit_logs_org_idx on public.audit_logs(organization_id, created_at desc);

-- Audit rows are append-only. The one permitted change is an FK clearing a deleted org or user.
create function private.audit_append_only() returns trigger language plpgsql set search_path = '' as $$
begin
  if tg_op = 'UPDATE' and new.action = old.action and new.detail = old.detail and new.created_at = old.created_at
     and new.target_id is not distinct from old.target_id
     and (new.organization_id is null or new.organization_id = old.organization_id)
     and (new.actor_id is null or new.actor_id = old.actor_id) then return new; end if;
  raise exception 'audit_logs is append-only';
end $$;
create trigger audit_append_only before update or delete on public.audit_logs
  for each row execute function private.audit_append_only();

create trigger touch before update on public.runtime_instances for each row execute function private.touch_updated_at();

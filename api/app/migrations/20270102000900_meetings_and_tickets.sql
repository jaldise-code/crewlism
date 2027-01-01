-- Meetings booked through a linked calendar, and tickets made in a linked ticket system. Written by the API only.
create table public.meetings (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  integration_id uuid not null references public.integrations(id) on delete cascade,
  conversation_id uuid references public.conversations(id) on delete set null,
  starts_at timestamptz not null,
  ends_at timestamptz not null check (ends_at > starts_at),
  name text not null,
  email text not null,
  reason text not null default '',
  status text not null default 'booked' check (status in ('booked','cancelled')),
  created_at timestamptz not null default now()
);
create index meetings_calendar_idx on public.meetings(integration_id, starts_at) where status = 'booked';
create index meetings_org_idx on public.meetings(organization_id, starts_at desc);
create index meetings_conversation_idx on public.meetings(conversation_id);

create table public.tickets (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  integration_id uuid not null references public.integrations(id) on delete cascade,
  request_id uuid not null references public.team_requests(id) on delete cascade,
  external_id text,             -- null while it is being made, empty when the system doesn't tell us
  url text,
  seen text[] not null default '{}', -- answers already passed on to the visitor
  checked_at timestamptz not null default now(),
  created_at timestamptz not null default now(),
  unique (integration_id, request_id)
);
create index tickets_org_idx on public.tickets(organization_id, created_at desc);
create index tickets_request_idx on public.tickets(request_id);
create index tickets_poll_idx on public.tickets(checked_at) where external_id <> '';

do $$ declare t text; begin
  foreach t in array array['meetings','tickets'] loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
    execute format('grant select on public.%I to authenticated', t);
    execute format('create policy member_read on public.%I for select to authenticated using (private.is_member(organization_id))', t);
    if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
      execute format('alter publication supabase_realtime add table public.%I', t);
    end if;
  end loop;
end $$;

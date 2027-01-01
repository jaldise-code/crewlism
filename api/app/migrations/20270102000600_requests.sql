-- Requests for the team (questions, appointments, callbacks), a backup AI model, and booking settings.

alter table public.ai_employees
  add column backup_credential_id uuid,
  add column backup_model text,
  add column booking_url text,
  add column booking_requests boolean not null default true,
  add column booking_reply_time text,
  add constraint ai_employees_backup_credential_fkey foreign key (organization_id, backup_credential_id)
    references public.provider_credentials(organization_id, id) on delete set null (backup_credential_id);

-- The question a team member's message answers, shown to the customer above the reply.
alter table public.messages add column regarding text;

create table public.team_requests (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  conversation_id uuid not null,
  employee_id uuid,
  kind text not null check (kind in ('question','appointment','callback')),
  summary text not null,
  details jsonb not null default '{}',      -- name, phone, email, preferred_times
  cause text,                               -- why the AI employee passed it on, for the team only
  status text not null default 'new' check (status in ('new','contacted','booked','closed')),
  handled_by uuid references public.profiles(id) on delete set null,
  handled_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key (organization_id, conversation_id) references public.conversations(organization_id, id) on delete cascade,
  foreign key (organization_id, employee_id) references public.ai_employees(organization_id, id) on delete set null (employee_id)
);
create index team_requests_org_idx on public.team_requests(organization_id, status, created_at desc);
create index team_requests_conversation_idx on public.team_requests(conversation_id);
create index team_requests_employee_idx on public.team_requests(employee_id);
alter table public.team_requests enable row level security;
revoke all on public.team_requests from anon, authenticated;
grant select on public.team_requests to authenticated;
create policy member_read on public.team_requests for select to authenticated using (private.is_member(organization_id));
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.team_requests;
  end if;
end $$;

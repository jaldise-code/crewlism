-- Live calls: customer portraits, speech and avatar providers, and call records.

alter table public.model_providers drop constraint model_providers_adapter_check;
alter table public.model_providers add constraint model_providers_adapter_check check (adapter in ('openai','anthropic','elevenlabs','simli'));
insert into public.model_providers (key,name,adapter,base_url,requires_base_url,requires_key,capabilities,docs_url,sort_order) values
 ('elevenlabs','ElevenLabs (voice)','elevenlabs','https://api.elevenlabs.io/v1',false,true,array['tts'],'https://elevenlabs.io/app/settings/api-keys',70),
 ('simli','Simli (live avatar)','simli','https://api.simli.ai',false,true,array['avatar'],'https://app.simli.com',80);

alter table public.ai_employees
  add column calls_enabled boolean not null default false,
  add column call_daily_minutes int not null default 60 check (call_daily_minutes between 1 and 1440),
  add column avatar_image text,                       -- path in the avatars bucket, written by the API only
  add column avatar_credential_id uuid,
  add column face jsonb not null default '{}',        -- {"id","source":"photo"|"ready_made","status":"building"|"ready"|"failed"}, written by the API only
  add constraint ai_employees_avatar_credential_fkey foreign key (organization_id, avatar_credential_id)
    references public.provider_credentials(organization_id, id) on delete set null (avatar_credential_id);

create table public.calls (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  employee_id uuid not null,
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  voice text not null check (voice in ('browser','provider')),
  avatar text not null check (avatar in ('portrait','live')),
  started_at timestamptz not null default now(),
  last_seen_at timestamptz not null default now(),
  ended_at timestamptz,
  foreign key (organization_id, employee_id) references public.ai_employees(organization_id, id) on delete cascade
);
create index calls_employee_idx on public.calls(employee_id, started_at desc);
create index calls_org_idx on public.calls(organization_id, started_at desc);
create index calls_conversation_idx on public.calls(conversation_id);
alter table public.calls enable row level security;
revoke all on public.calls from anon, authenticated;
grant select on public.calls to authenticated;
create policy member_read on public.calls for select to authenticated using (private.is_member(organization_id));

-- Private bucket. The API serves portraits to customers' websites, and only its secret key can write.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
  values ('avatars', 'avatars', false, 5242880, array['image/webp']) on conflict (id) do nothing;

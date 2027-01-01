-- AI employees, providers, knowledge, conversations and usage.
-- Composite (organization_id, id) keys make cross-tenant references impossible at the database level.

create table public.model_providers (
  key text primary key,
  name text not null,
  adapter text not null check (adapter in ('openai','anthropic')),
  base_url text,
  requires_base_url boolean not null default false,
  requires_key boolean not null default true,
  capabilities text[] not null,
  docs_url text,
  sort_order int not null default 0
);
insert into public.model_providers (key,name,adapter,base_url,requires_base_url,requires_key,capabilities,docs_url,sort_order) values
 ('openai','OpenAI','openai','https://api.openai.com/v1',false,true,array['llm','embeddings','stt','tts'],'https://platform.openai.com/api-keys',10),
 ('anthropic','Anthropic','anthropic','https://api.anthropic.com/v1',false,true,array['llm'],'https://console.anthropic.com/settings/keys',20),
 ('gemini','Google Gemini','openai','https://generativelanguage.googleapis.com/v1beta/openai',false,true,array['llm'],'https://aistudio.google.com/apikey',30),
 ('openrouter','OpenRouter','openai','https://openrouter.ai/api/v1',false,true,array['llm'],'https://openrouter.ai/keys',40),
 ('compatible','OpenAI-compatible endpoint','openai',null,true,true,array['llm','embeddings','stt','tts'],null,50),
 ('self_hosted','Self-hosted model','openai',null,true,false,array['llm','embeddings','stt','tts'],null,60);

create table public.provider_credentials (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  provider_key text not null references public.model_providers(key),
  label text not null check (char_length(label) between 1 and 80),
  base_url text,
  secret_ciphertext text,
  secret_hint text not null default '',
  key_version int not null default 1,
  status text not null default 'unverified' check (status in ('unverified','valid','invalid')),
  status_detail text,
  last_validated_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, id)
);

create table public.ai_employees (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 80),
  role_title text not null default '',
  department text not null default '',
  responsibilities text not null default '',
  avatar jsonb not null default '{"preset":"elena"}',
  voice jsonb not null default '{"language":"en-US","profile":"clara","speed":1.0}',
  tone text not null default 'friendly' check (tone in ('friendly','professional','conversational','formal')),
  greeting text not null default '',
  policy_rules text not null default '',
  autonomy text not null default 'inform' check (autonomy in ('inform','assist','execute')),
  ai_mode text not null default 'byok' check (ai_mode in ('platform','byok')),
  llm_credential_id uuid,
  llm_model text,
  llm_params jsonb not null default '{}',
  embedding_credential_id uuid,
  embedding_model text,
  speech_credential_id uuid,
  tts_model text,
  stt_model text,
  status text not null default 'draft' check (status in ('draft','live','paused')),
  published_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, id),
  foreign key (organization_id, llm_credential_id) references public.provider_credentials(organization_id, id) on delete set null (llm_credential_id),
  foreign key (organization_id, embedding_credential_id) references public.provider_credentials(organization_id, id) on delete set null (embedding_credential_id),
  foreign key (organization_id, speech_credential_id) references public.provider_credentials(organization_id, id) on delete set null (speech_credential_id)
);
create index ai_employees_org_idx on public.ai_employees(organization_id, created_at);

create table public.integrations (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  provider text not null check (provider in ('shopify','woocommerce','wordpress','hubspot','square','rest','mcp')),
  name text not null,
  config jsonb not null default '{}',
  secret_ciphertext text,
  key_version int not null default 1,
  tools jsonb not null default '[]',          -- [{name, description, effect, enabled, parameters}]
  status text not null default 'pending' check (status in ('pending','connected','reauth','error')),
  status_detail text,
  last_checked_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, id)
);

create table public.knowledge_sources (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  kind text not null check (kind in ('website','file','article','faq','catalogue','api')),
  name text not null check (char_length(name) between 1 and 200),
  config jsonb not null default '{}',
  storage_path text,
  integration_id uuid,
  status text not null default 'queued' check (status in ('queued','processing','available','error')),
  status_detail text,
  version int not null default 0,
  item_count int not null default 0,
  size_bytes bigint not null default 0,
  sync_interval_hours int check (sync_interval_hours between 1 and 720),
  last_synced_at timestamptz,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, id),
  foreign key (organization_id, integration_id) references public.integrations(organization_id, id) on delete cascade
);
create index knowledge_sources_org_idx on public.knowledge_sources(organization_id, created_at desc);

create table public.employee_knowledge (
  organization_id uuid not null,
  employee_id uuid not null,
  source_id uuid not null,
  primary key (employee_id, source_id),
  foreign key (organization_id, employee_id) references public.ai_employees(organization_id, id) on delete cascade,
  foreign key (organization_id, source_id) references public.knowledge_sources(organization_id, id) on delete cascade
);
create index employee_knowledge_source_idx on public.employee_knowledge(source_id);

create table public.employee_integrations (
  organization_id uuid not null,
  employee_id uuid not null,
  integration_id uuid not null,
  primary key (employee_id, integration_id),
  foreign key (organization_id, employee_id) references public.ai_employees(organization_id, id) on delete cascade,
  foreign key (organization_id, integration_id) references public.integrations(organization_id, id) on delete cascade
);

create table public.knowledge_chunks (
  id bigint generated always as identity primary key,
  organization_id uuid not null,
  source_id uuid not null,
  version int not null,
  ordinal int not null,
  title text not null default '',
  url text,
  content text not null,
  metadata jsonb not null default '{}',
  embedding extensions.vector(1536),
  embedding_model text,
  tsv tsvector generated always as (
    setweight(to_tsvector('simple', title), 'A') || setweight(to_tsvector('english', content), 'B')) stored,
  foreign key (organization_id, source_id) references public.knowledge_sources(organization_id, id) on delete cascade
);
create index knowledge_chunks_source_idx on public.knowledge_chunks(organization_id, source_id, version);
create index knowledge_chunks_tsv_idx on public.knowledge_chunks using gin(tsv);
create index knowledge_chunks_embedding_idx on public.knowledge_chunks using hnsw (embedding extensions.vector_cosine_ops);

create table public.deployments (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  employee_id uuid not null,
  public_id text not null unique,
  name text not null default 'Website',
  channel text not null default 'website' check (channel in ('website','wordpress','shopify','react','npm','react_native','ios','android','rest','custom')),
  allowed_domains text[] not null default '{}',
  appearance jsonb not null default '{"mode":"floating","position":"bottom-right","theme":"light"}',
  status text not null default 'active' check (status in ('active','paused')),
  verified_at timestamptz,
  last_seen_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organization_id, id),
  foreign key (organization_id, employee_id) references public.ai_employees(organization_id, id) on delete cascade
);
create index deployments_org_idx on public.deployments(organization_id);

create table public.conversations (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  employee_id uuid not null,
  deployment_id uuid,
  channel text not null default 'website',
  is_test boolean not null default false,
  customer_name text,
  customer_email text,
  customer_meta jsonb not null default '{}',
  subject text not null default '',
  status text not null default 'active' check (status in ('active','escalated','human','resolved')),
  escalation_reason text,
  assigned_to uuid references public.profiles(id) on delete set null,
  internal_notes text not null default '',
  last_message_at timestamptz not null default now(),
  resolved_at timestamptz,
  created_at timestamptz not null default now(),
  unique (organization_id, id),
  foreign key (organization_id, employee_id) references public.ai_employees(organization_id, id) on delete cascade,
  foreign key (organization_id, deployment_id) references public.deployments(organization_id, id) on delete set null (deployment_id)
);
create index conversations_inbox_idx on public.conversations(organization_id, status, last_message_at desc);
create index conversations_employee_idx on public.conversations(employee_id, created_at);

create table public.messages (
  id bigint generated always as identity primary key,
  organization_id uuid not null,
  conversation_id uuid not null,
  sender text not null check (sender in ('customer','employee','human','system')),
  author_id uuid references public.profiles(id) on delete set null,
  content text not null,
  citations jsonb not null default '[]',
  actions jsonb not null default '[]',
  feedback smallint check (feedback in (-1, 1)),
  correction text,
  model text,
  input_tokens int not null default 0,
  output_tokens int not null default 0,
  latency_ms int,
  created_at timestamptz not null default now(),
  foreign key (organization_id, conversation_id) references public.conversations(organization_id, id) on delete cascade
);
create index messages_conversation_idx on public.messages(conversation_id, id);

create table public.action_requests (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null,
  conversation_id uuid not null,
  integration_id uuid not null,
  tool text not null,
  arguments jsonb not null default '{}',
  status text not null default 'pending' check (status in ('pending','approved','rejected','executed','failed')),
  result jsonb,
  decided_by uuid references public.profiles(id) on delete set null,
  decided_at timestamptz,
  created_at timestamptz not null default now(),
  foreign key (organization_id, conversation_id) references public.conversations(organization_id, id) on delete cascade,
  foreign key (organization_id, integration_id) references public.integrations(organization_id, id) on delete cascade
);
create index action_requests_org_idx on public.action_requests(organization_id, status, created_at desc);

create table public.unanswered_questions (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  employee_id uuid,
  question text not null,
  times_asked int not null default 1,
  status text not null default 'open' check (status in ('open','answered','dismissed')),
  created_at timestamptz not null default now(),
  last_asked_at timestamptz not null default now(),
  foreign key (organization_id, employee_id) references public.ai_employees(organization_id, id) on delete cascade
);
create unique index unanswered_open_idx on public.unanswered_questions(organization_id, employee_id, md5(lower(question))) where status = 'open';

create table public.usage_records (
  id bigint generated always as identity primary key,
  organization_id uuid not null references public.organizations(id) on delete cascade,
  employee_id uuid,
  metric text not null,
  quantity bigint not null,
  provider text,
  model text,
  billed_to text not null default 'customer' check (billed_to in ('platform','customer')),
  created_at timestamptz not null default now()
);
create index usage_records_org_idx on public.usage_records(organization_id, metric, created_at desc);

create table public.usage_counters (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  metric text not null,
  period_start timestamptz not null,
  used bigint not null default 0,
  alerted boolean not null default false,
  primary key (organization_id, metric, period_start)
);

-- Atomic allowance check. The counter row lock makes concurrent requests queue rather than overshoot.
create function private.consume_usage(p_org uuid, p_metric text, p_qty bigint)
returns table (allowed boolean, used bigint, limit_value bigint, crossed_threshold boolean)
language plpgsql security definer set search_path = '' as $$
declare v_start timestamptz; v_cap int; v_pct int; v_enabled boolean; v_limit bigint; v_used bigint; v_alerted boolean;
begin
  select s.current_period_start, s.conversation_cap, s.alert_threshold_pct into v_start, v_cap, v_pct
    from public.subscriptions s where s.organization_id = p_org;
  select e.enabled, e.limit_value into v_enabled, v_limit
    from public.entitlements e where e.organization_id = p_org and e.key = p_metric;
  if v_start is null or not coalesce(v_enabled, false) then
    return query select false, 0::bigint, 0::bigint, false; return;
  end if;
  if p_metric = 'conversations' and v_cap is not null then v_limit := least(coalesce(v_limit, v_cap), v_cap); end if;
  insert into public.usage_counters (organization_id, metric, period_start) values (p_org, p_metric, v_start) on conflict do nothing;
  select c.used, c.alerted into v_used, v_alerted from public.usage_counters c
    where c.organization_id = p_org and c.metric = p_metric and c.period_start = v_start for update;
  if v_limit is not null and v_used + p_qty > v_limit then
    return query select false, v_used, v_limit, false; return;
  end if;
  v_used := v_used + p_qty;
  crossed_threshold := v_limit is not null and not v_alerted and v_used * 100 >= v_limit * v_pct;
  update public.usage_counters c set used = v_used, alerted = c.alerted or crossed_threshold
    where c.organization_id = p_org and c.metric = p_metric and c.period_start = v_start;
  return query select true, v_used, v_limit, crossed_threshold;
end $$;

create trigger touch before update on public.provider_credentials for each row execute function private.touch_updated_at();
create trigger touch before update on public.ai_employees for each row execute function private.touch_updated_at();
create trigger touch before update on public.integrations for each row execute function private.touch_updated_at();
create trigger touch before update on public.knowledge_sources for each row execute function private.touch_updated_at();
create trigger touch before update on public.deployments for each row execute function private.touch_updated_at();

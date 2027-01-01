-- Row Level Security. Browsers may READ their own tenant's rows. Almost all writes go through the
-- platform API, which checks permission, entitlement and writes an audit record.

create function private.is_member(p_org uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.organization_members
                 where organization_id = p_org and user_id = (select auth.uid()))
$$;
create function private.has_permission(p_org uuid, p_permission text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.organization_members m join public.roles r on r.key = m.role
                 where m.organization_id = p_org and m.user_id = (select auth.uid()) and p_permission = any(r.permissions))
$$;
create function private.shares_org(p_user uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.organization_members a join public.organization_members b using (organization_id)
                 where a.user_id = (select auth.uid()) and b.user_id = p_user)
$$;

revoke all on all functions in schema private from public;
grant usage on schema private to authenticated;
grant execute on function private.is_member(uuid), private.has_permission(uuid, text), private.shares_org(uuid) to authenticated;

do $$ declare t text; begin
  for t in select tablename from pg_tables where schemaname = 'public' loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon, authenticated', t);
  end loop;
end $$;
alter default privileges in schema public revoke all on tables from anon, authenticated;

-- Public catalogue
grant select on public.plans, public.model_providers, public.roles to anon, authenticated;
create policy read_all on public.plans for select to anon, authenticated using (true);
create policy read_all on public.model_providers for select to anon, authenticated using (true);
create policy read_all on public.roles for select to anon, authenticated using (true);

-- Profiles: only name and avatar are user-editable; is_platform_admin is never writable from a browser.
grant select, update (full_name, avatar_url) on public.profiles to authenticated;
create policy read_self_or_colleague on public.profiles for select to authenticated using (id = (select auth.uid()) or private.shares_org(id));
create policy update_self on public.profiles for update to authenticated using (id = (select auth.uid())) with check (id = (select auth.uid()));

grant select on public.organizations to authenticated;
create policy member_read on public.organizations for select to authenticated using (private.is_member(id));

-- Tables any member may read in full
do $$ declare t text; begin
  foreach t in array array['organization_members','subscriptions','entitlements','ai_employees','knowledge_sources','employee_knowledge',
    'employee_integrations','deployments','conversations','messages','action_requests','unanswered_questions','usage_records','usage_counters','automations'] loop
    execute format('grant select on public.%I to authenticated', t);
    execute format('create policy member_read on public.%I for select to authenticated using (private.is_member(organization_id))', t);
  end loop;
end $$;

-- Permission-gated reads
grant select on public.invoices, public.audit_logs, public.webhook_deliveries to authenticated;
create policy billing_read on public.invoices for select to authenticated using (private.has_permission(organization_id, 'billing.manage'));
create policy audit_read on public.audit_logs for select to authenticated using (private.has_permission(organization_id, 'audit.read'));
create policy developer_read on public.webhook_deliveries for select to authenticated using (private.has_permission(organization_id, 'developer.manage'));

-- Secret-bearing tables: column grants keep ciphertext and hashes unreadable even to the owning tenant.
grant select (id, organization_id, email, role, invited_by, expires_at, accepted_at, revoked_at, created_at) on public.invitations to authenticated;
create policy members_read on public.invitations for select to authenticated using (private.has_permission(organization_id, 'members.manage'));
grant select (id, organization_id, provider_key, label, base_url, secret_hint, status, status_detail, last_validated_at, created_at) on public.provider_credentials to authenticated;
create policy member_read on public.provider_credentials for select to authenticated using (private.is_member(organization_id));
grant select (id, organization_id, provider, name, config, tools, status, status_detail, last_checked_at, created_at) on public.integrations to authenticated;
create policy member_read on public.integrations for select to authenticated using (private.is_member(organization_id));
grant select (id, organization_id, name, prefix, scopes, last_used_at, expires_at, revoked_at, created_at) on public.api_keys to authenticated;
create policy developer_read on public.api_keys for select to authenticated using (private.has_permission(organization_id, 'developer.manage'));
grant select (id, organization_id, url, events, enabled, created_at) on public.webhook_endpoints to authenticated;
create policy developer_read on public.webhook_endpoints for select to authenticated using (private.has_permission(organization_id, 'developer.manage'));
grant select (id, organization_id, region, state, version, last_heartbeat_at, last_backup_at, created_at) on public.runtime_instances to authenticated;
create policy member_read on public.runtime_instances for select to authenticated using (private.is_member(organization_id));

-- User-owned rows
grant select, update (read_at) on public.notifications to authenticated;
create policy own_read on public.notifications for select to authenticated using (user_id = (select auth.uid()) and private.is_member(organization_id));
create policy own_update on public.notifications for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
grant select, insert, update on public.notification_preferences to authenticated;
create policy own_read on public.notification_preferences for select to authenticated using (user_id = (select auth.uid()));
create policy own_insert on public.notification_preferences for insert to authenticated with check (user_id = (select auth.uid()) and private.is_member(organization_id));
create policy own_update on public.notification_preferences for update to authenticated using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()) and private.is_member(organization_id));

-- knowledge_chunks, billing_events, jobs, device_tokens and runtime_events have RLS on and no policy: API only.

-- Realtime publishes under the same RLS policies.
do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.notifications, public.conversations, public.messages,
      public.knowledge_sources, public.action_requests;
  end if;
end $$;

-- Private bucket for knowledge uploads; only the API's secret key touches it.
insert into storage.buckets (id, name, public, file_size_limit) values ('knowledge', 'knowledge', false, 20971520)
  on conflict (id) do nothing;

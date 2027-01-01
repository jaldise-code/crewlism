-- Two-step sign-in. People who switched it on must also pass the second step before any of their data can be read.

create function private.second_step_done() returns boolean
language sql stable security definer set search_path = '' as $$
  select coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
      or not exists (select 1 from auth.mfa_factors where user_id = (select auth.uid()) and status = 'verified')
$$;
revoke all on function private.second_step_done() from public;
grant execute on function private.second_step_done() to authenticated;

-- Every tenant policy uses one of these three, so new tables are covered too.
create or replace function private.is_member(p_org uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.organization_members
                 where organization_id = p_org and user_id = (select auth.uid())) and (select private.second_step_done())
$$;
create or replace function private.has_permission(p_org uuid, p_permission text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.organization_members m join public.roles r on r.key = m.role
                 where m.organization_id = p_org and m.user_id = (select auth.uid()) and p_permission = any(r.permissions)) and (select private.second_step_done())
$$;
create or replace function private.shares_org(p_user uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.organization_members a join public.organization_members b using (organization_id)
                 where a.user_id = (select auth.uid()) and b.user_id = p_user) and (select private.second_step_done())
$$;

-- A person's own rows are found by their ID alone, so those tables need the check themselves.
do $$ declare t text; begin
  foreach t in array array['profiles','notifications','notification_preferences'] loop
    execute format('create policy second_step on public.%I as restrictive for all to authenticated using ((select private.second_step_done())) with check ((select private.second_step_done()))', t);
  end loop;
end $$;

-- Lets the web apps show the code screen. It only tells people about themselves.
create function public.second_step_needed() returns boolean
language sql stable security invoker set search_path = '' as $$ select not private.second_step_done() $$;
revoke all on function public.second_step_needed() from public, anon;
grant execute on function public.second_step_needed() to authenticated;

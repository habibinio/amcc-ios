-- ============================================================
-- AMCC — a member can ask for their account to be deleted, from the app
--
-- For the amcc repo: give it the next migration number there
-- (supabase/migrations/0NN_account_deletion_requests.sql) when it is adopted.
-- Applied to STAGING (prmqhjnjflqfixdtfdak) on 2026-11-27 as
-- "ios_account_deletion_requests". NOT on production: that is the owner's call.
--
-- Why: App Store guideline 5.1.1(v) wants an app with sign-in to let people
-- start deleting their account from inside the app. The Privacy Policy
-- (048) already promises an answer within 30 days, and that some records
-- (billing history, signed forms, incident records) are kept for the periods
-- it lists. So this is a REQUEST, not an instant delete: staff finish it with
-- anonymise_member() (017) and by deleting the login in Authentication.
--
-- What it does:
--   * account_deletion_requests: one row per request; at most one OPEN
--     request per login, so pressing the button twice is harmless.
--   * request_account_deletion(): the only way in. Works for a login that is
--     linked to a member AND for one that is not (that login is an account too).
--     Tells every active Admin through the staff app's Notifications, and
--     writes an audit row.
--   * A member reads only their own requests; admins read and close them.
-- Never deletes anything itself.
-- ============================================================

create table if not exists public.account_deletion_requests (
  id           text primary key,
  auth_id      uuid not null,
  member_id    text references public.members(id) on delete set null,
  email        text not null default '',
  source       text not null default 'app' check (source in ('app', 'portal', 'desk')),
  status       text not null default 'open' check (status in ('open', 'done', 'cancelled')),
  requested_at timestamptz not null default now(),
  closed_at    timestamptz,
  closed_by    text not null default '',
  note         text not null default ''
);

create unique index if not exists account_deletion_requests_one_open
  on public.account_deletion_requests (auth_id) where status = 'open';
create index if not exists account_deletion_requests_member_idx
  on public.account_deletion_requests (member_id);

alter table public.account_deletion_requests enable row level security;

revoke all on table public.account_deletion_requests from anon, authenticated;
grant select, update on table public.account_deletion_requests to authenticated;

drop policy if exists adr_read on public.account_deletion_requests;
create policy adr_read on public.account_deletion_requests
  for select to authenticated
  using (auth_id = (select auth.uid()) or private.is_admin());

drop policy if exists adr_admin_update on public.account_deletion_requests;
create policy adr_admin_update on public.account_deletion_requests
  for update to authenticated
  using (private.is_admin()) with check (private.is_admin());
-- No insert or delete policy: request_account_deletion() is the only door.

create or replace function public.request_account_deletion()
returns json
language plpgsql security definer set search_path = public as $$
declare
  v_uid    uuid := (select auth.uid());
  v_member text := private.my_member_id();
  v_email  text := coalesce(auth.jwt() ->> 'email', '');
  v_name   text := '';
  v_row    account_deletion_requests%rowtype;
  v_who    text;
  v_day    text;
begin
  if v_uid is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;

  select * into v_row from account_deletion_requests
   where auth_id = v_uid and status = 'open';
  if found then
    return json_build_object(
      'id', v_row.id,
      'requested_on', to_char(v_row.requested_at at time zone 'America/New_York', 'YYYY-MM-DD'),
      'already', true);
  end if;

  if v_member is not null then
    select trim(coalesce(first_name, '') || ' ' || coalesce(last_name, ''))
      into v_name from members where id = v_member;
  end if;

  insert into account_deletion_requests (id, auth_id, member_id, email, source)
  values ('dr_' || replace(gen_random_uuid()::text, '-', ''), v_uid, v_member, v_email, 'app')
  returning * into v_row;

  v_day := to_char(v_row.requested_at at time zone 'America/New_York', 'YYYY-MM-DD');
  v_who := case
    when v_member is not null then coalesce(nullif(v_name, ''), 'A member') || ' (' || v_member || ')'
    else coalesce(nullif(v_email, ''), 'A login') || ' (not linked to a member)'
  end;

  -- Every active Admin sees it in the staff app: Messages -> Notifications.
  insert into notifications (id, staff_id, kind, title, body, severity)
  select 'nt_' || replace(gen_random_uuid()::text, '-', ''), s.id, 'membership',
         'Account deletion request',
         v_who || ' asked from the iPhone app on ' || v_day || ' for their account to be deleted'
           || case when v_email <> '' then ' (login ' || v_email || ')' else '' end
           || '. Answer within 30 days, as the Privacy Policy promises: anonymise the member record, '
           || 'delete the login in Supabase -> Authentication -> Users, and tell them what was kept '
           || '(signed forms, billing history, incident records). Request ' || v_row.id || '.',
         'alert'
    from staff s
   where s.role = 'Admin' and s.status = 'active';

  perform private.audit(
    case when v_member is not null then 'member.deletion_requested' else 'auth.deletion_requested' end,
    case when v_member is not null then 'member' else 'auth' end,
    coalesce(v_member, v_uid::text),
    coalesce(nullif(v_name, ''), v_email),
    null,
    jsonb_build_object('request', v_row.id, 'source', 'app'),
    'Asked from the app for their account to be deleted',
    'notice');

  return json_build_object('id', v_row.id, 'requested_on', v_day, 'already', false);
end $$;

revoke all on function public.request_account_deletion() from public, anon;
grant execute on function public.request_account_deletion() to authenticated;

comment on table public.account_deletion_requests is
  'Requests to delete an account, made by the member (the iPhone app). Staff finish them: anonymise_member() and delete the login in Authentication. At most one open request per login.';
comment on function public.request_account_deletion() is
  'Signed-in caller asks for their OWN account to be deleted. Records one open request per login (a second call returns the first), notifies every active Admin, audits. Deletes nothing.';

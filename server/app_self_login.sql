-- ============================================================
-- AMCC — members' own app logins (built, switched OFF)
--
-- For the amcc repo: give it the next migration number there when adopted.
-- Applied to STAGING (prmqhjnjflqfixdtfdak) on 2026-11-27 as
-- "ios_app_self_login". NOT on production: that is the owner's call, and it
-- only matters once the centre's email works (a new login has to confirm its
-- email address).
--
-- Owner's decision (2026-11-27): the join form works now; members making
-- their own login is built but stays off until the centre's email works.
--
--   settings.app_self_login_open   the switch, default OFF (admin turns it on)
--   public.app_features()          anyone: which app features are on
--   public.claim_my_membership()   a signed-in login with no member links
--                                  itself to ONE member record, only when the
--                                  card number, the date of birth AND the email
--                                  on file all match the login, the record has
--                                  no login yet, and the switch is on.
--                                  Rate-limited (5 tries an hour per login), audited.
-- ============================================================

alter table public.settings add column if not exists app_self_login_open boolean not null default false;
comment on column public.settings.app_self_login_open is
  'Members may make their own app login and link it to their record (claim_my_membership). Off until the centre''s email works (owner, 2026-11-27).';

create or replace function public.app_features()
returns json
language sql stable security definer set search_path = public as $$
  select json_build_object('self_login', coalesce((select app_self_login_open from settings where id = 1), false))
$$;
revoke all on function public.app_features() from public;
grant execute on function public.app_features() to anon, authenticated;

create or replace function public.claim_my_membership(p_card text, p_dob date)
returns json
language plpgsql security definer set search_path = public as $$
declare
  v_uid   uuid := (select auth.uid());
  v_email text := lower(btrim(coalesce(auth.jwt() ->> 'email', '')));
  v_card  text := regexp_replace(coalesce(p_card, ''), '\s', '', 'g');
  v_id    text;
  v_name  text;
  v_n     int;
begin
  if v_uid is null then
    raise exception 'Sign in first.' using errcode = '42501';
  end if;
  if not coalesce((select app_self_login_open from settings where id = 1), false) then
    raise exception 'Linking your own membership is not open yet. Please ask the front desk.' using errcode = 'P0001';
  end if;
  if exists (select 1 from members where auth_id = v_uid) then
    raise exception 'This login is already linked to a membership.' using errcode = 'P0001';
  end if;
  if not private.rate_limit_hit('claim_uid_h', v_uid::text, 5, interval '1 hour') then
    raise exception 'Too many tries. Please wait an hour, or ask the front desk.' using errcode = 'P0001';
  end if;

  select count(*), min(m.id) into v_n, v_id
    from members m
   where v_card <> '' and p_dob is not null and v_email <> ''
     and regexp_replace(coalesce(m.fob_id, ''), '\s', '', 'g') = v_card
     and m.dob = p_dob
     and lower(btrim(coalesce(m.email, ''))) = v_email
     and m.auth_id is null
     and m.merged_into is null
     and m.anonymised_at is null;
  -- The same answer whatever did not match: nothing says which part was wrong.
  if v_n <> 1 then
    raise exception 'Those details did not match. Please check them, or ask the front desk.' using errcode = 'P0001';
  end if;

  select trim(coalesce(first_name, '') || ' ' || coalesce(last_name, '')) into v_name from members where id = v_id;
  -- guard_member_self_write freezes auth_id for a member's own writes; this
  -- function has already checked everything above.
  perform set_config('app.amcc_privileged', '1', true);
  update members set auth_id = v_uid where id = v_id and auth_id is null;
  perform set_config('app.amcc_privileged', '', true);

  perform private.audit('member.self_linked', 'member', v_id, v_name, null,
    jsonb_build_object('source', 'app'), 'Member linked their own app login', 'notice');
  return json_build_object('member_id', v_id);
end $$;
revoke all on function public.claim_my_membership(text, date) from public, anon;
grant execute on function public.claim_my_membership(text, date) to authenticated;

comment on function public.claim_my_membership(text, date) is
  'A signed-in login links itself to ONE member record: card number + date of birth + email on file must all match, the record has no login, settings.app_self_login_open is on. Rate-limited, audited.';

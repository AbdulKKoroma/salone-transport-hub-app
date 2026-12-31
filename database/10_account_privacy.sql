-- Account-owner operations. No caller-supplied account ID.
begin;
create table public.account_closure_requests (
  owner_id uuid primary key references public.profiles(id) on delete cascade,
  requested_at timestamptz not null default now()
);
alter table public.account_closure_requests enable row level security;
revoke all on public.account_closure_requests from public, anon, authenticated;
grant select on public.account_closure_requests to authenticated;
create policy closure_owner_or_admin on public.account_closure_requests
for select to authenticated using (owner_id=auth.uid() or public.is_active_admin());

create function public.export_my_account() returns jsonb
language plpgsql stable security definer set search_path='' as $$
declare me public.profiles%rowtype;
begin
  select * into strict me from public.profiles where id=auth.uid();
  -- Suspended users retain access to their own privacy records.
  return jsonb_build_object(
    'schema_version',1,'exported_at',now(),'profile',to_jsonb(me),
    'email',(select email from auth.users where id=me.id),
    'driver',(select to_jsonb(d)-'verified_by' from public.drivers d where profile_id=me.id),
    'profile_photo',(select picture from public.profile_photos where owner_id=me.id),
    'trips',coalesce((select jsonb_agg(to_jsonb(r)-'passenger_id'-'driver_id'-'submission_key' order by r.request_id)
       from public.transport_requests r where me.id in (r.passenger_id,r.driver_id)),'[]'),
    'payments',coalesce((select jsonb_agg(to_jsonb(p) order by p.payment_id) from public.payments p
       join public.transport_requests r using(request_id) where me.id in (r.passenger_id,r.driver_id)),'[]'),
    'my_reviews',coalesce((select jsonb_agg(to_jsonb(r)-'driver_id') from public.reviews r where passenger_id=me.id),'[]'),
    'my_fare_reports',coalesce((select jsonb_agg(to_jsonb(r)-'reviewed_by') from public.fare_reports r where passenger_id=me.id),'[]'),
    'my_user_reports',coalesce((select jsonb_agg(to_jsonb(r)-'reviewed_by'-'subject_id') from public.user_reports r where reporter_id=me.id),'[]'),
    'notifications',coalesce((select jsonb_agg(to_jsonb(n) order by notification_id) from public.notifications n where recipient_id=me.id),'[]'),
    'closure_requested_at',(select requested_at from public.account_closure_requests where owner_id=me.id));
end $$;

create function public.close_my_account(confirmation text) returns text
language plpgsql security definer set search_path='' as $$
declare me public.profiles%rowtype; recent boolean;
begin
  select * into strict me from public.profiles where id=auth.uid() for update;
  if confirmation is distinct from 'DELETE' then raise exception 'Type DELETE to confirm.'; end if;
  -- Authenticated JWT AMR time, rather than the refreshable JWT issue time.
  select exists(select 1 from jsonb_array_elements(coalesce(
    nullif(current_setting('request.jwt.claims',true),'')::jsonb->'amr','[]')) m
    where m->>'method' in ('password','otp','oauth','totp')
    and to_timestamp((m->>'timestamp')::double precision) between now()-interval '10 minutes' and now()+interval '30 seconds') into recent;
  if not recent then raise exception 'Sign out and sign in again before requesting deletion.'; end if;
  -- Destructive cascades would erase other participants' shared trip history.
  -- Restrict those cases and staff/suspended identities to documented review.
  if me.role='administrator' or me.is_suspended or
     exists(select 1 from public.transport_requests where me.id in (driver_id,passenger_id)) or
     exists(select 1 from public.user_reports where me.id in (reporter_id,subject_id)) then
    insert into public.account_closure_requests(owner_id) values(me.id) on conflict do nothing;
    return 'review_requested';
  end if;
  delete from auth.users where id=me.id;
  return 'deleted';
end $$;
revoke all on function public.export_my_account(), public.close_my_account(text) from public,anon;
grant execute on function public.export_my_account(), public.close_my_account(text) to authenticated;
notify pgrst,'reload schema';
commit;

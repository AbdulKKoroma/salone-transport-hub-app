begin;
alter function public.export_my_account() rename to export_my_account_base;
revoke all on function public.export_my_account_base() from public,anon,authenticated;
create function public.export_my_account() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare me uuid:=auth.uid();out_data jsonb;
begin
 select public.export_my_account_base() into strict out_data;
 return out_data || jsonb_build_object(
 'regular_rides',coalesce((select jsonb_agg(jsonb_build_object('plan',p.id,'state',p.state,'first_day',p.first_day,'last_day',p.last_day,'outward',p.outward,'return',p.homeward,'legs',(select jsonb_agg(jsonb_build_object('leg',l.id,'departure',l.departure,'state',l.state)) from public.regular_legs l where l.plan_id=p.id))) from public.regular_plans p where me in(p.passenger,p.driver)),'[]'),
 'school_arrangements',coalesce((select jsonb_agg(jsonb_build_object('plan',s.plan,'consented_at',s.consented_at,'collector_accepted',s.collector_accepted,'child_count',s.children)) from public.school_arrangements s join public.regular_plans p on p.id=s.plan where me=p.passenger or me=s.collector),'[]'),
 'my_handover_events',coalesce((select jsonb_agg(jsonb_build_object('leg',e.leg_id,'event',e.event,'at',e.happened_at)) from public.trip_events e where e.actor=me),'[]'),
 'payment_cases',coalesce((select jsonb_agg(to_jsonb(c)-'raised_by'-'resolved_by') from public.payment_cases c join public.transport_requests r on r.request_id=c.ride where me in(r.driver_id,r.passenger_id)),'[]'),
 'merchant_orders',coalesce((select jsonb_agg(jsonb_build_object('trip',o.ride,'amount',o.amount,'state',o.state,'created',o.created_at)) from public.orange_orders o join public.transport_requests r on r.request_id=o.ride where r.passenger_id=me),'[]'));
end $$;
revoke all on function public.export_my_account() from public,anon;
grant execute on function public.export_my_account() to authenticated;
create or replace function public.close_my_account(confirmation text) returns text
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
  if me.role='administrator' or me.is_suspended or exists(select from public.school_arrangements where collector=me.id) or
     exists(select 1 from public.transport_requests where me.id in (driver_id,passenger_id)) or
     exists(select 1 from public.user_reports where me.id in (reporter_id,subject_id)) then
    insert into public.account_closure_requests(owner_id) values(me.id) on conflict do nothing;
    return 'review_requested';
  end if;
  delete from auth.users where id=me.id;
  return 'deleted';
end $$;
notify pgrst,'reload schema';
commit;

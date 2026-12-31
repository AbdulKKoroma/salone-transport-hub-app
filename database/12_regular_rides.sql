begin;
create table public.regular_plans(
 id bigint generated always as identity primary key,
 previous_trip bigint not null references public.transport_requests on delete cascade,
 passenger uuid not null references public.profiles, driver uuid not null references public.drivers(profile_id),
 first_day date not null,last_day date not null,outward time not null,homeward time not null,
 state text not null default 'offered' check(state in ('offered','accepted','declined','cancelled')),
 unique(previous_trip,first_day,last_day,outward,homeward));
create table public.regular_legs(
 id bigint generated always as identity primary key,plan_id bigint not null references public.regular_plans on delete cascade,
 departure timestamptz not null, return_leg boolean not null,
 state text not null default 'scheduled' check(state in ('scheduled','arrived','travelling','complete','skipped')),
 unique(plan_id,departure));
create table public.trip_events(
 id bigint generated always as identity primary key,leg_id bigint not null references public.regular_legs on delete cascade,
 happened_at timestamptz not null default now(),actor uuid references public.profiles on delete set null,event text not null,
 unique(leg_id,event));
create table public.regular_pickup_checks(
 leg_id bigint primary key references public.regular_legs on delete cascade,
 code text not null, expires_at timestamptz not null, failures integer not null default 0);
alter table public.regular_plans enable row level security;
alter table public.regular_legs enable row level security;
alter table public.trip_events enable row level security;
alter table public.regular_pickup_checks enable row level security;
revoke all on public.regular_plans,public.regular_legs,public.trip_events,public.regular_pickup_checks from public,anon,authenticated;
grant select on public.regular_plans,public.regular_legs,public.trip_events to authenticated;
create policy regular_participant on public.regular_plans for select to authenticated using (
 auth.uid() in (passenger,driver) and exists(select from public.profiles p where p.id=auth.uid() and not p.is_suspended));
create policy leg_participant on public.regular_legs for select to authenticated using (
 exists(select from public.regular_plans p where p.id=plan_id));
create policy event_participant on public.trip_events for select to authenticated using (
 exists(select from public.regular_legs l where l.id=leg_id));
-- Pickup checks are private to the RPCs, with no client policy or table grant.
create index regular_driver on public.regular_plans(driver,state);
create index regular_owner on public.regular_plans(passenger,state);
create function public.offer_regular_ride(ride bigint,first_day date,last_day date,outward time,homeward time)
returns bigint language plpgsql security definer set search_path='' as $$
declare r public.transport_requests%rowtype; plan bigint; today date:=(now() at time zone 'Africa/Freetown')::date;
begin
 select * into strict r from public.transport_requests where request_id=ride and status='completed' and passenger_id=auth.uid();
 perform 1 from public.profiles where id=r.passenger_id and role='passenger' and not is_suspended for update;
 if not found or not exists(select from public.drivers d join public.profiles p on p.id=d.profile_id where d.profile_id=r.driver_id and d.is_verified and not p.is_suspended and p.role='driver') then raise exception 'Both accounts and the verified driver must be active.'; end if;
 if first_day is null or last_day is null or outward is null or homeward is null or first_day<today or first_day>today+90 or last_day<first_day or last_day-first_day>27 or homeward<=outward or
 not exists(select from generate_series(0,last_day-first_day) s where extract(isodow from first_day+s)<=5 and ((first_day+s+outward) at time zone 'Africa/Freetown')>now())
 then raise exception 'Choose future weekday departures within a four-week period.';end if;
 select p.id into plan from public.regular_plans p where (p.previous_trip,p.first_day,p.last_day,p.outward,p.homeward)=(ride,offer_regular_ride.first_day,offer_regular_ride.last_day,offer_regular_ride.outward,offer_regular_ride.homeward);
 if found then return plan;end if;
 if (select count(*) from public.regular_plans p where p.passenger=r.passenger_id and p.state in ('offered','accepted') and p.last_day>=today)>=5 then raise exception 'Finish or cancel an existing arrangement first.';end if;
 insert into public.regular_plans(previous_trip,passenger,driver,first_day,last_day,outward,homeward) values(ride,r.passenger_id,r.driver_id,first_day,last_day,outward,homeward) returning id into plan;
 insert into public.regular_legs(plan_id,departure,return_leg)
 select plan,((first_day+s+t) at time zone 'Africa/Freetown'),t=homeward from generate_series(0,last_day-first_day) s cross join unnest(array[outward,homeward]) t
 where extract(isodow from first_day+s)<=5 and ((first_day+s+outward) at time zone 'Africa/Freetown')>now();
 insert into public.notifications(recipient_id,message,request_id) values(r.driver_id,'New regular ride offer · PLAN-'||plan,ride);
 return plan;
end $$;

create function public.answer_regular_ride(plan bigint,decision text) returns void language plpgsql security definer set search_path='' as $$
declare p public.regular_plans%rowtype;
begin
 select * into strict p from public.regular_plans where id=plan and auth.uid() in (passenger,driver) for update;
 if not exists(select from public.profiles where id=auth.uid() and not is_suspended and ((id=p.driver and role='driver') or (id=p.passenger and role='passenger'))) then raise exception 'An active participant is required.';end if;
 if decision='cancelled' and auth.uid()=p.passenger and p.state in ('offered','accepted') then
   if exists(select from public.regular_legs where plan_id=plan and state in ('arrived','travelling')) then raise exception 'Finish the active leg before cancelling.';end if;
 elsif auth.uid()=p.driver and decision in ('accepted','declined') and p.state='offered' then
   perform 1 from public.drivers where profile_id=p.driver and is_verified for update;
   if not found or not exists(select from public.profiles where id=p.passenger and not is_suspended) then raise exception 'Arrangement unavailable.';end if;
   if decision='accepted' and exists(select from public.regular_legs a join public.regular_legs b on a.departure=b.departure join public.regular_plans q on q.id=b.plan_id where a.plan_id=plan and q.driver=p.driver and q.state='accepted' and b.state<>'skipped') then raise exception 'A departure overlaps another accepted plan.';end if;
 else raise exception 'This decision is unavailable.';end if;
 update public.regular_plans set state=decision where id=plan;
 insert into public.notifications(recipient_id,message,request_id) values(case when auth.uid()=p.driver then p.passenger else p.driver end,'Regular ride '||decision||' · PLAN-'||plan,p.previous_trip);
end $$;

create function public.regular_leg_action(leg bigint,action text,pickup_code text default null) returns text
language plpgsql security definer set search_path='' as $$
declare p public.regular_plans%rowtype;l public.regular_legs%rowtype;c public.regular_pickup_checks%rowtype; updated text; token text;
begin
 select q.* into strict p from public.regular_plans q join public.regular_legs x on x.plan_id=q.id where x.id=leg and auth.uid() in(q.driver,q.passenger) and q.state='accepted' for update of q;
 select * into strict l from public.regular_legs where id=leg for update;
 if not exists(select from public.drivers d join public.profiles a on a.id=d.profile_id where a.id=p.driver and a.role='driver' and not a.is_suspended and d.is_verified) or
 not exists(select from public.profiles where id=p.passenger and role='passenger' and not is_suspended) then raise exception 'This arrangement is unavailable.';end if;
 if action='skip' and auth.uid()=p.passenger and l.state='scheduled' and l.departure>now() then updated:='skipped';
 elsif action='arrive' and auth.uid()=p.driver and l.state='scheduled' and now() between l.departure-interval '30 minutes' and l.departure+interval '2 hours' then updated:='arrived';
 elsif action='code' and auth.uid()=p.passenger and l.state='arrived' and now()<l.departure+interval '2 hours' then
   select * into c from public.regular_pickup_checks where leg_id=leg;
   if found and c.expires_at>now() then
     if c.failures>=5 then raise exception 'Too many attempts. Wait until the ten-minute code expires.';end if;
     return c.code;
   end if;
   token:=lpad(((('x'||substr(replace(gen_random_uuid()::text,'-',''),1,7))::bit(28)::integer)%1000000)::text,6,'0');
   insert into public.regular_pickup_checks values(leg,token,now()+interval '10 minutes',0) on conflict(leg_id) do update set code=excluded.code,expires_at=excluded.expires_at,failures=0;
   return token;
 elsif action='depart' and auth.uid()=p.driver and l.state='arrived' and now()<l.departure+interval '2 hours' then
   select * into c from public.regular_pickup_checks where leg_id=leg;
   if not found or c.expires_at<=now() or c.failures>=5 then return 'Ask the passenger for a valid pickup code.';end if;
   if c.code is distinct from pickup_code then update public.regular_pickup_checks set failures=failures+1 where leg_id=leg;return 'Incorrect pickup code.';end if;
   delete from public.regular_pickup_checks where leg_id=leg;
   updated:='travelling';
 elsif action='finish' and auth.uid()=p.driver and l.state='travelling' then updated:='complete';
 else raise exception 'Refresh the schedule and check the departure time.';end if;
 update public.regular_legs set state=updated where id=leg;
 insert into public.trip_events(leg_id,actor,event) values(leg,auth.uid(),updated);
 insert into public.notifications(recipient_id,message,request_id) values(case when auth.uid()=p.driver then p.passenger else p.driver end,'Regular ride '||updated||' · LEG-'||leg,p.previous_trip);
 return updated;
end $$;
revoke all on function public.offer_regular_ride(bigint,date,date,time,time),public.answer_regular_ride(bigint,text),public.regular_leg_action(bigint,text,text) from public,anon;
grant execute on function public.offer_regular_ride(bigint,date,date,time,time),public.answer_regular_ride(bigint,text),public.regular_leg_action(bigint,text,text) to authenticated;
notify pgrst,'reload schema';
commit;

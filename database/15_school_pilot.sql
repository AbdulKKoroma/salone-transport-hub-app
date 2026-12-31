begin;
create table public.school_driver_checks(driver uuid primary key references public.drivers(profile_id),reviewer uuid references public.profiles,checked_at timestamptz not null default now(),plate text not null,vehicle_make text not null,vehicle_model text not null,colour text not null,passenger_seats int not null);
create table public.school_arrangements(plan bigint primary key references public.regular_plans on delete cascade,collector uuid not null references public.profiles,children integer not null check(children between 1 and 4),consented_at timestamptz not null default now(),collector_accepted boolean not null default false);
create table public.school_codes(leg bigint primary key references public.regular_legs on delete cascade,stage text not null,code text not null,until_at timestamptz not null,attempts int not null default 0);
alter table public.school_driver_checks enable row level security;
alter table public.school_arrangements enable row level security;
alter table public.school_codes enable row level security;
revoke all on public.school_driver_checks,public.school_arrangements,public.school_codes from public,anon,authenticated;
-- No direct table policy: all access is projected by role-bound functions.
create function public.school_driver_review(target uuid,approve boolean,checks text[],make text,model text,colour text,seats int) returns void language plpgsql security definer set search_path='' as $$
declare plate text;
begin
 if auth.uid() is null or not public.is_active_admin() or approve is null then raise exception 'Active administrator required.';end if;
 select d.plate_number into strict plate from public.drivers d join public.profiles p on d.profile_id=p.id where p.id=target and p.role='driver' and (not approve or (d.is_verified and not p.is_suspended)) for update of d;
 if approve then
   if length(trim(coalesce(make,''))) not between 1 and 60 or length(trim(coalesce(model,''))) not between 1 and 60 or length(trim(coalesce(colour,''))) not between 1 and 40 or seats is null or seats not between 1 and 60 or checks is null or not checks @> array['licence','vehicle','plate','references'] then raise exception 'Complete every independent check.';end if;
   insert into public.school_driver_checks(driver,reviewer,plate,vehicle_make,vehicle_model,colour,passenger_seats) values(target,auth.uid(),plate,trim(make),trim(model),trim(colour),seats) on conflict(driver) do update set checked_at=now(),reviewer=excluded.reviewer,plate=excluded.plate,vehicle_make=excluded.vehicle_make,vehicle_model=excluded.vehicle_model,colour=excluded.colour,passenger_seats=excluded.passenger_seats;
 else
   delete from public.school_driver_checks where driver=target;
   with halted as (update public.regular_plans p set state='cancelled' where driver=target and state in('accepted','offered') and exists(select from public.school_arrangements s where s.plan=p.id) returning p.passenger,p.id)
   insert into public.notifications(recipient_id,message) select passenger,'School arrangement stopped. Contact your assigned adults · PLAN-'||id from halted;
 end if;
 insert into public.audit_logs(actor_id,action,table_name,record_id,details)values(auth.uid(),case when approve then 'APPROVE' else 'WITHDRAW' end,'school_driver_checks',target::text,jsonb_build_object('checked',checks));
end $$;

create function public.school_suspension_guard() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.is_suspended and not old.is_suspended then
   delete from public.school_driver_checks where driver=new.id;
   with halted as (update public.regular_plans p set state='cancelled' from public.school_arrangements s where p.id=s.plan and new.id in(p.driver,p.passenger,s.collector) and state in('accepted','offered') returning p.passenger,p.driver,s.collector,p.id)
   insert into public.notifications(recipient_id,message) select adult,'School arrangement interrupted. Contact the assigned adults · PLAN-'||id from halted cross join lateral unnest(array[passenger,driver,collector]) adult;
 end if;return new;
end $$;
create trigger stop_school_on_suspension after update of is_suspended on public.profiles for each row execute function public.school_suspension_guard();
create function public.offer_school_ride(ride bigint,first_day date,last_day date,outward time,homeward time,receiver text,riders int,consent boolean) returns bigint language plpgsql security definer set search_path='' as $$
declare r public.transport_requests%rowtype;person uuid;existing bigint;selected bigint;
begin
 select * into strict r from public.transport_requests where request_id=ride and passenger_id=auth.uid() and status='completed';
 perform 1 from public.profiles where id=auth.uid() and role='passenger' and not is_suspended for update;
 if not found or consent is distinct from true or riders is null or riders not between 1 and 4 then raise exception 'Check guardian consent and seating on the original booking.';end if;
 if not exists(select from public.school_driver_checks c join public.drivers d on d.profile_id=c.driver where c.driver=r.driver_id and c.plate=d.plate_number and c.passenger_seats>=riders) then raise exception 'The driver needs a separate school-run review.';end if;
 select id into strict person from public.profiles where role='passenger' and not is_suspended and id<>auth.uid() and username=lower(trim(receiver));
 select p.id into existing from public.regular_plans p where (p.previous_trip,p.first_day,p.last_day,p.outward,p.homeward)=(ride,offer_school_ride.first_day,offer_school_ride.last_day,offer_school_ride.outward,offer_school_ride.homeward);
 if found then
   if exists(select from public.school_arrangements where plan=existing and collector=person and children=riders) then return existing;end if;
   raise exception 'There is already a different arrangement for these times.';
 end if;
 selected:=public.offer_regular_ride(ride,first_day,last_day,outward,homeward);
 insert into public.school_arrangements(plan,collector,children) values(selected,person,riders);
 insert into public.notifications(recipient_id,message) values(person,'A school handover invitation is waiting. Open School handovers.');
 return selected;
end $$;

-- Keep legacy regular-ride clients from marking a school pickup or completion.
alter function public.regular_leg_action(bigint,text,text) rename to ordinary_regular_leg_action;
revoke all on function public.ordinary_regular_leg_action(bigint,text,text) from public,anon,authenticated;
create function public.regular_leg_action(leg bigint,action text,pickup_code text default null) returns text language plpgsql security definer set search_path='' as $$
begin
 if exists(select from public.regular_legs l join public.school_arrangements s on s.plan=l.plan_id where l.id=leg) and action is distinct from 'skip' then raise exception 'Use School handovers for this leg.';end if;
 return public.ordinary_regular_leg_action(leg,action,pickup_code);
end $$;

create function public.school_board() returns setof jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('plan',p.id,'state',p.state,'consented',s.collector_accepted,'first_day',p.first_day,'last_day',p.last_day,
 'guardian',gp.full_name,'driver',dp.full_name,'collector',cp.full_name,
 'vehicle',case when s.collector_accepted or auth.uid()=p.passenger then (select concat_ws(' · ',vehicle_make,vehicle_model,colour,plate) from public.school_driver_checks where driver=p.driver) end,
 'role',case auth.uid() when p.passenger then 'guardian' when p.driver then 'driver' else 'collector' end,
 'legs',coalesce((select jsonb_agg(jsonb_build_object('leg',l.id,'return_leg',l.return_leg,'departure',l.departure,'state',l.state,
 'contact_phone',case when s.collector_accepted and p.state='accepted' and l.state not in ('complete','skipped') and now() between l.departure-interval '30 minutes' and l.departure+interval '3 hours' then case when auth.uid()=p.driver then gp.phone else dp.phone end end,
 'children',case when auth.uid()=p.passenger or (s.collector_accepted and p.state='accepted' and l.state not in('complete','skipped') and now() between l.departure-interval '30 minutes' and l.departure+interval '3 hours') then s.children end,
 'events',(select coalesce(jsonb_agg(jsonb_build_object('event',e.event,'time',e.happened_at) order by e.id),'[]') from public.trip_events e where e.leg_id=l.id)) order by l.departure) from public.regular_legs l where l.plan_id=p.id and (auth.uid()=p.passenger or s.collector_accepted)),'[]'))
 from public.school_arrangements s join public.regular_plans p on p.id=s.plan join public.profiles gp on gp.id=p.passenger join public.profiles dp on dp.id=p.driver join public.profiles cp on cp.id=s.collector join public.profiles me on me.id=auth.uid() and not me.is_suspended
 where (me.id in(p.passenger,s.collector) and me.role='passenger') or (me.id=p.driver and me.role='driver' and exists(select from public.school_driver_checks where driver=me.id))
 order by p.id desc limit 20
$$;
create function public.answer_school_invite(target bigint,accept boolean) returns void language plpgsql security definer set search_path='' as $$
declare p public.regular_plans%rowtype;
begin
 select q.* into strict p from public.regular_plans q join public.school_arrangements s on s.plan=q.id where q.id=target and s.collector=auth.uid() and q.state in('offered','accepted') and exists(select from public.profiles where id=auth.uid() and role='passenger' and not is_suspended) for update of q;
 if accept is null then raise exception 'Choose a response.';end if;
 if accept and exists(select from public.school_arrangements where plan=target and collector_accepted) then return;end if;
 update public.school_arrangements set collector_accepted=accept where plan=p.id;
 if not accept then update public.regular_plans set state='cancelled' where id=p.id;end if;
 insert into public.notifications(recipient_id,message) values(p.passenger,'School handover invitation updated · PLAN-'||p.id);
end $$;

create function public.school_handover(target bigint,action text,provided text default null) returns text language plpgsql security definer set search_path='' as $$
declare l public.regular_legs%rowtype;p public.regular_plans%rowtype;s public.school_arrangements%rowtype;c public.school_codes%rowtype;
 adult uuid;stage text;event_name text;code_value text;
begin
 select q.* into strict p from public.regular_plans q join public.regular_legs k on k.plan_id=q.id join public.school_arrangements a on a.plan=q.id
 where k.id=target and q.state='accepted' and a.collector_accepted and auth.uid() in(q.passenger,q.driver,a.collector) for update of q;
 select * into strict s from public.school_arrangements where plan=p.id;
 if (select count(*) from public.profiles where id in(p.passenger,p.driver,s.collector) and not is_suspended and ((id=p.driver and role='driver') or (id<>p.driver and role='passenger')))<>3 or
 not exists(select from public.school_driver_checks sc join public.drivers d on d.profile_id=sc.driver and d.is_verified and d.plate_number=sc.plate where d.profile_id=p.driver) then raise exception 'School approval or participant access has changed.';end if;
 select * into strict l from public.regular_legs where id=target for update;
 if l.state in ('complete','skipped') or now() not between l.departure-interval '30 minutes' and l.departure+interval '3 hours' then raise exception 'Handover unavailable outside this active leg.';end if;
 if l.state='arrived' then stage:='pickup';adult:=case when l.return_leg then s.collector else p.passenger end;
 elsif l.state='travelling' and exists(select from public.trip_events where leg_id=target and event='destination arrival') then stage:='dropoff';adult:=case when l.return_leg then p.passenger else s.collector end;end if;
 if action='onway' and l.state='scheduled' and auth.uid()=p.driver then
   if exists(select from public.trip_events where leg_id=target and event='on the way') then return 'on the way';end if;
   event_name:='on the way';
 elsif action='missed' and l.state='arrived' and auth.uid()=p.driver and exists(select from public.trip_events where leg_id=target and event='pickup arrival' and happened_at<=now()-interval '10 minutes') then
   event_name:='missed pickup';update public.regular_legs set state='skipped' where id=target;delete from public.school_codes where leg=target;
 elsif action='arrive' and l.state='scheduled' and auth.uid()=p.driver then event_name:='pickup arrival';update public.regular_legs set state='arrived' where id=target;
 elsif action='destination' and l.state='travelling' and auth.uid()=p.driver and stage is null then event_name:='destination arrival';
 elsif action='code' and auth.uid()=adult then
  select * into c from public.school_codes where leg=target and until_at>now();
  if found and c.stage=stage then if c.attempts>=5 then raise exception 'Wait for the current code to expire.';end if;return c.code;end if;
  code_value:=lpad(((('x'||substr(replace(gen_random_uuid()::text,'-',''),1,7))::bit(28)::integer)%1000000)::text,6,'0');
  insert into public.school_codes values(target,stage,code_value,now()+interval '10 minutes',0) on conflict(leg) do update set stage=excluded.stage,code=excluded.code,until_at=excluded.until_at,attempts=0;
  return code_value;
 elsif action='verify' and auth.uid()=p.driver and stage is not null then
  select * into c from public.school_codes where leg=target;
  if not found or c.stage<>stage or c.until_at<=now() or c.attempts>=5 then return 'An authorised adult must request a valid code.';end if;
  if c.code is distinct from provided then update public.school_codes set attempts=attempts+1 where leg=target;return 'Incorrect handover code.';end if;
  delete from public.school_codes where leg=target;
  event_name:=case when stage='pickup' then 'pickup verified' else 'handover verified' end;
  update public.regular_legs set state=case when stage='pickup' then 'travelling' else 'complete' end where id=target;
 else raise exception 'This account cannot perform that handover now.';end if;
 insert into public.trip_events(leg_id,actor,event)values(target,auth.uid(),event_name);
 insert into public.notifications(recipient_id,message) select id,'Your scheduled trip has an update. Open School handovers.' from unnest(array[p.passenger,s.collector]) id;
 return event_name;
end $$;
revoke all on function public.school_driver_review(uuid,boolean,text[],text,text,text,int),public.school_suspension_guard(),public.offer_school_ride(bigint,date,date,time,time,text,int,boolean),public.regular_leg_action(bigint,text,text),public.school_board(),public.answer_school_invite(bigint,boolean),public.school_handover(bigint,text,text) from public,anon;
grant execute on function public.school_driver_review(uuid,boolean,text[],text,text,text,int),public.offer_school_ride(bigint,date,date,time,time,text,int,boolean),public.regular_leg_action(bigint,text,text),public.school_board(),public.answer_school_invite(bigint,boolean),public.school_handover(bigint,text,text) to authenticated;
notify pgrst,'reload schema';
commit;

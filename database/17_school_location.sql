begin;
create table public.school_vehicle_fixes(
 leg bigint primary key references public.regular_legs on delete cascade,
 lat double precision not null check(lat between -90 and 90),
 lng double precision not null check(lng between -180 and 180),
 observed_at timestamptz not null default now());
alter table public.school_vehicle_fixes enable row level security;
revoke all on public.school_vehicle_fixes from public,anon,authenticated;
create function public.school_vehicle_position(target bigint,op text,latitude double precision default null,longitude double precision default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare p public.regular_plans%rowtype;l public.regular_legs%rowtype;s public.school_arrangements%rowtype;
begin
 select q.* into strict p from public.regular_plans q join public.school_arrangements a on a.plan=q.id join public.regular_legs k on k.plan_id=q.id where k.id=target and auth.uid() in(q.driver,q.passenger,a.collector) for share of q;
 select * into strict l from public.regular_legs where id=target for share;
 select * into strict s from public.school_arrangements where plan=p.id;
 if op='withdraw' and auth.uid()=p.driver then delete from public.school_vehicle_fixes where leg=target;return null;end if;
 if p.state<>'accepted' or not s.collector_accepted or l.state not in('scheduled','arrived','travelling') or
 now() not between l.departure-interval '30 minutes' and l.departure+interval '3 hours' or
 (select count(*) from public.profiles where id in(p.passenger,p.driver,s.collector) and not is_suspended and ((id=p.driver and role='driver') or (id<>p.driver and role='passenger')))<>3 or
 not exists(select from public.school_driver_checks c join public.drivers d on d.profile_id=c.driver and d.is_verified and d.plate_number=c.plate where d.profile_id=p.driver) then
   if op='read' then return null;end if;raise exception 'Location window closed.';
 end if;
 if op='can_share' and auth.uid()=p.driver then return 'true'::jsonb;end if;
 if op='publish' and auth.uid()=p.driver and latitude between -90 and 90 and longitude between -180 and 180 then
   insert into public.school_vehicle_fixes values(target,latitude,longitude,now()) on conflict(leg) do update set lat=excluded.lat,lng=excluded.lng,observed_at=excluded.observed_at;
   return null;
 elsif op='read' then
   return (select to_jsonb(f)-'leg' from public.school_vehicle_fixes f where leg=target and observed_at>now()-interval '45 seconds');
 end if;raise exception 'Invalid location request.';
end $$;

create function public.clear_school_leg_fix() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_table_name='regular_plans' then
   if new.state='cancelled' or new.state='declined' then delete from public.school_vehicle_fixes where leg in(select id from public.regular_legs where plan_id=new.id);end if;
 elsif new.state in('complete','skipped') then delete from public.school_vehicle_fixes where leg=new.id;end if;
 return new;
end $$;
create trigger clear_ended_school_fix after update of state on public.regular_legs for each row execute function public.clear_school_leg_fix();
create trigger clear_stopped_school_fixes after update of state on public.regular_plans for each row execute function public.clear_school_leg_fix();
revoke all on function public.school_vehicle_position(bigint,text,double precision,double precision),public.clear_school_leg_fix() from public,anon;
grant execute on function public.school_vehicle_position(bigint,text,double precision,double precision) to authenticated;
notify pgrst,'reload schema';
commit;

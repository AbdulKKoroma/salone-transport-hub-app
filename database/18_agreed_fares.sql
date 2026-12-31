begin;
create table public.ride_offers(
 ride bigint primary key references public.transport_requests on delete cascade,revision integer not null,
 proposed_by uuid not null references public.profiles,amount numeric(12,2) not null,ceiling numeric(12,2),
 state text not null check(state in('offered','accepted','declined')),updated_at timestamptz not null default now());
alter table public.ride_offers enable row level security;
revoke all on public.ride_offers from public,anon,authenticated;
grant select on public.ride_offers to authenticated;
create policy see_assigned_offer on public.ride_offers for select to authenticated using(
 exists(select from public.profiles where id=auth.uid() and not is_suspended) and exists(select from public.transport_requests r where r.request_id=ride and auth.uid() in(r.driver_id,r.passenger_id)));
create function public.negotiate_ride(target bigint,operation text,expected int,price numeric default null) returns void language plpgsql security definer set search_path='' as $$
declare r public.transport_requests%rowtype;o public.ride_offers%rowtype;cap numeric;peer uuid;
begin
 select * into strict r from public.transport_requests where request_id=target and auth.uid() in(passenger_id,driver_id) and status='confirmed' and started_at is null and pay_currency='NLe' for update;
 if (select count(*) from public.profiles p where not p.is_suspended and ((p.id=r.passenger_id and p.role='passenger') or (p.id=r.driver_id and p.role='driver')))<>2 then raise exception 'Both participants must be active.';end if;
 select * into o from public.ride_offers where ride=target;
 if expected is distinct from coalesce(o.revision,0) then raise exception 'The offer changed. Refresh before responding.';end if;
 cap:=case when o.ride is null then r.pay_amount else o.ceiling end;
 if operation='offer' then
   if o.state='accepted' or (o.state='offered' and o.proposed_by=auth.uid()) or coalesce(o.revision,0)>=12 or price is null or price::text in('NaN','Infinity','-Infinity') or price<=0 or price>100000 or price<>round(price,2) or price>cap then raise exception 'Enter a positive fare within the original quote and wait for the other participant.';end if;
   insert into public.ride_offers values(target,1,auth.uid(),price,cap,'offered',now()) on conflict(ride) do update set revision=ride_offers.revision+1,proposed_by=excluded.proposed_by,amount=excluded.amount,state='offered',updated_at=now();
 elsif operation in('accept','decline') and o.state='offered' and (o.proposed_by<>auth.uid() or operation='decline') then
   update public.ride_offers set state=case operation when 'accept' then 'accepted' else 'declined' end,revision=revision+1,updated_at=now() where ride=target;
   if operation='accept' then update public.transport_requests set pay_amount=o.amount,fare_total_nle=o.amount,pay_rate_nle=1,fare_text='Agreed fare · NLe '||o.amount where request_id=target;end if;
 else raise exception 'This response is unavailable.';end if;
 peer:=case auth.uid() when r.driver_id then r.passenger_id else r.driver_id end;
 insert into public.notifications(recipient_id,message,request_id) values(peer,'Fare discussion updated · '||r.request_code,target);
end $$;
create function public.guard_pending_offer() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if old.started_at is null and new.started_at is not null and exists(select from public.ride_offers where ride=new.request_id and state='offered') then raise exception 'Accept or decline the outstanding fare offer before starting.';end if;
 return new;
end $$;
create trigger guard_pending_fare before update of started_at on public.transport_requests for each row execute function public.guard_pending_offer();
revoke all on function public.negotiate_ride(bigint,text,int,numeric),public.guard_pending_offer() from public,anon;
grant execute on function public.negotiate_ride(bigint,text,int,numeric) to authenticated;
notify pgrst,'reload schema';
commit;

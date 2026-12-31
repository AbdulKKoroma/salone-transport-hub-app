begin;
-- Passenger accounts act for an adult. Children ride under a guardian's account.
create function public.check_new_account() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if not exists(select from auth.users where id=new.id and raw_user_meta_data->'adult_account'='true'::jsonb) then
 raise exception 'An adult must create the account. Children travel through a guardian.';end if;
 return new;
end $$;
create trigger adult_signup before insert on public.profiles for each row execute function public.check_new_account();
alter table public.profiles add constraint profile_name_size check(length(btrim(full_name)) between 2 and 100 and length(country) between 1 and 80) not valid;

create function public.validate_trip_quote() returns trigger language plpgsql security definer set search_path='' as $$
declare a public.places%rowtype;b public.places%rowtype;m public.transport_modes%rowtype;
 km integer;custom_a boolean;custom_b boolean;known boolean:=false;unit numeric;total numeric;
begin
 if auth.uid() is null and current_setting('role',true) not in ('anon','authenticated') then return new;end if;
 select * into strict a from public.places where place_id=new.pickup_place_id;
 select * into strict b from public.places where place_id=new.destination_place_id;
 select * into strict m from public.transport_modes where mode_name=new.mode_name;
 if new.people<1 or new.free_seats<0 or new.people+new.free_seats>m.seat_capacity or (not m.is_per_passenger and new.free_seats<>0)
 or length(coalesce(new.note,''))>500 then raise exception 'Check the seat count and note length.';end if;
 custom_a:=coalesce(nullif(btrim(new.pickup_label),''),a.name)<>a.name;
 custom_b:=coalesce(nullif(btrim(new.destination_label),''),b.name)<>b.name;
 if not custom_a and not custom_b then
 select f.amount_nle into unit from public.fares f where f.mode_name=m.mode_name and
 ((least(f.from_place_id,f.to_place_id)=least(a.place_id,b.place_id) and greatest(f.from_place_id,f.to_place_id)=greatest(a.place_id,b.place_id))
 or (f.is_flat and a.area='City' and b.area='City')) order by f.is_flat limit 1;
 known:=found;
 end if;
 if not known then
 km:=case when a.area=b.area or (a.area in ('City','Peninsula') and b.area in ('City','Peninsula'))
 then abs(a.km_from_freetown-b.km_from_freetown) else a.km_from_freetown+b.km_from_freetown end
 +3*custom_a::int+3*custom_b::int;
 if (m.mode_name='Kekeh' and (a.area not in ('City','Peninsula') or b.area not in ('City','Peninsula')))
 or (m.mode_name in ('Kekeh','Okada') and km>60) or (m.mode_name='Bus' and km<20) then raise exception 'Mode unavailable for route';end if;
 unit:=round(2*(m.base_fare_nle+m.rate_per_km_nle*km))/2;
 end if;
 total:=unit*case when m.is_per_passenger then new.people+new.free_seats else 1 end;
 if new.pay_currency<>'NLe' or new.fare_total_nle is distinct from total or new.pay_amount is distinct from total then
 raise exception 'Fare has changed. Refresh the route and fare before booking.'; end if;
 new.fare_text:=case when total is null then 'Agree a fare before travel' when m.is_per_passenger then
 'NLe '||total||' for '||(new.people+new.free_seats)||' seat(s)' else 'NLe '||total||' for the whole trip' end;
 return new;
end $$;
create trigger verify_booked_quote before insert on public.transport_requests for each row execute function public.validate_trip_quote();
-- New offers only for private hire or discretionary fares. Existing discussions can finish.
create function public.check_offer_mode() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if not exists(select from public.ride_offers where ride=new.ride) and not exists
 (select from public.transport_requests where request_id=new.ride and (mode_name in ('Private vehicle','Taxi (private hire)') or pay_amount is null))
 then raise exception 'Shared rides use the quoted seat fare.';end if;
 return new;
end $$;
create trigger eligible_fare_offer before insert on public.ride_offers for each row execute function public.check_offer_mode();
revoke all on function public.check_new_account(),public.validate_trip_quote(),public.check_offer_mode() from public,anon,authenticated;
-- Read restrictions also apply after an account has been suspended with a live session.
create function public.active_account() returns boolean language sql stable security definer set search_path='' as $$
 select exists(select from public.profiles where id=auth.uid() and not is_suspended)
$$;
revoke all on function public.active_account() from public,anon;
grant execute on function public.active_account() to authenticated;
do $$ declare t text; begin
 foreach t in array array['drivers','transport_requests','payments','notifications','fare_reports','user_reports','audit_logs','ride_offers','payment_cases'] loop
 execute format('create policy account_active on public.%I as restrictive for all to authenticated using ((select public.active_account())) with check ((select public.active_account()))',t);
 end loop;
end $$;
create or replace function public.record_trip_payment(ride bigint, choice text, agreed numeric default null)
returns void language plpgsql security definer set search_path='' as $$
declare r public.transport_requests%rowtype; total numeric; new_id bigint;
begin
 select * into strict r from public.transport_requests where request_id=ride and passenger_id=auth.uid()
 and status='completed' and exists(select 1 from public.profiles where id=auth.uid() and not is_suspended) for update;
 if choice is null or choice not in ('Cash to driver','Orange Money','Afrimoney') then
   raise exception 'Choose cash or an external wallet. Update older versions of the app.'; end if;
 total:=coalesce(r.pay_amount,case when r.pay_currency='NLe' then r.fare_total_nle end);
 if total is null or total::text in ('NaN','Infinity','-Infinity') or round(total,2)<=0 then raise exception 'A positive trip fare is required.'; end if;
 insert into public.payments(request_id,method,currency,amount,status) values
 (ride,choice,r.pay_currency,total,'reported; awaiting driver confirmation')
 on conflict(request_id) do nothing returning payment_id into new_id;
 if new_id is not null then
   insert into public.notifications(recipient_id,message,request_id) values
   (r.driver_id,'Payment reported. Confirm receipt · '||r.request_code,ride),
   (r.passenger_id,'Payment recorded; awaiting driver confirmation · '||r.request_code,ride);
 elsif not exists(select 1 from public.payments where request_id=ride and method=choice and amount=round(total,2)) then
   raise exception 'A different payment is already recorded. Refresh this trip.'; end if;
end $$;
create function public.require_priced_departure() returns trigger language plpgsql set search_path='' as $$
begin
 if old.started_at is null and new.started_at is not null and new.pay_amount is null and new.fare_total_nle is null then raise exception 'Agree the trip fare together before departure.';end if;
 return new;
end $$;
revoke all on function public.require_priced_departure() from public,anon,authenticated;
create trigger require_priced_departure before update of started_at on public.transport_requests for each row execute function public.require_priced_departure();
-- Only trigger invocations require these historical security-definer trigger functions.
revoke all on function public.record_fare_history(), public.log_transport_request_changes(),public.handle_new_user() from public,anon,authenticated;
alter function public.is_active_admin() set search_path='';
alter function public.get_available_requests() set search_path='';
notify pgrst,'reload schema';
commit;

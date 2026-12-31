begin;
\ir fixtures/mobility.inc
insert into public.transport_requests(request_id,passenger_id,driver_id,pickup_place_id,destination_place_id,pickup_label,mode_name,people,status,pay_amount,fare_total_nle) overriding system value select 970002,passenger_id,driver_id,1,2,'Landmark','Private vehicle',2,'confirmed',24,24 from public.transport_requests where request_id=970001;
set local role authenticated;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000001',true);
select public.negotiate_ride(970002,'offer',0,18);
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000005',true);
do $$begin assert not exists(select from public.ride_offers);end$$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000002',true);
do $$begin begin perform public.start_trip(970002);raise exception 'pending offer ignored' using errcode='XX000';exception when raise_exception then null;end;end$$;
select public.negotiate_ride(970002,'offer',1,20);
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000001',true);
do $$begin begin perform public.negotiate_ride(970002,'accept',1);raise exception 'stale offer' using errcode='XX000';exception when raise_exception then null;end;end$$;
select public.negotiate_ride(970002,'accept',2);
do $$begin assert exists(select from public.transport_requests where request_id=970002 and pay_amount=20 and fare_total_nle=20);end$$;
rollback;

begin;
\ir fixtures/mobility.inc
set local role authenticated;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000001',true);
select public.offer_regular_ride(970001,current_date+1,current_date+7,'07:00','16:00');
do $$begin assert jsonb_array_length(public.export_my_account()->'regular_rides')=1;
assert not has_function_privilege('authenticated','public.export_my_account_base()','execute');end$$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000005',true);
do $$begin assert jsonb_array_length(public.export_my_account()->'regular_rides')=0;end$$;
rollback;

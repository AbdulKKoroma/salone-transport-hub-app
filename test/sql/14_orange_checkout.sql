begin;
\ir fixtures/mobility.inc
do $$ begin assert not has_function_privilege('authenticated','public.orange_order_state(bigint,uuid,boolean,int)','execute');
assert not has_table_privilege('authenticated','public.orange_orders','select');end$$;
set local role service_role;
select set_config('test.ref',public.orange_order_state(970001,'77000000-0000-0000-0000-000000000001',true,500)->>'order_ref',true);
do $$begin assert (public.orange_order_state(970001,'77000000-0000-0000-0000-000000000001',true,500)->>'fresh')='false';end$$;
select public.orange_apply_result(current_setting('test.ref')::uuid,'pending','fixture-token','https://example.invalid/pay','fixture-notification');
do $$begin assert (public.orange_callback_order('fixture-notification')->>'order_ref')=current_setting('test.ref');assert public.orange_callback_order('unknown-token') is null;end$$;
set local role authenticated;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000001',true);
do $$begin begin perform public.record_trip_payment(970001,'Cash to driver',null);raise exception 'manual overlap' using errcode='XX000';exception when raise_exception then null;end;end$$;
set local role service_role;
select public.orange_apply_result(current_setting('test.ref')::uuid,'paid','fixture-token');
select public.orange_apply_result(current_setting('test.ref')::uuid,'paid','fixture-token');
reset role;
do $$begin assert (select count(*)=1 from public.payments where request_id=970001 and status='received by merchant' and amount=24);end$$;
rollback;

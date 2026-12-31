begin;
\ir fixtures/mobility.inc
set local role authenticated;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000004',true);
select public.school_driver_review('77000000-0000-0000-0000-000000000002',true,array['licence','vehicle','plate','references'],'Fixture','Vehicle','Green',4);
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000001',true);
select set_config('test.plan',public.offer_school_ride(970001,current_date+1,current_date+7,'07:00','16:00','mobility3',2,true)::text,true);
select set_config('test.leg',(select id::text from public.regular_legs where not return_leg order by id limit 1),true);
select set_config('test.return',(select id::text from public.regular_legs where return_leg order by id limit 1),true);
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000003',true);
do $$begin assert(select jsonb_array_length(b->'legs')=0 from public.school_board()b);end$$;
select public.answer_school_invite(current_setting('test.plan')::bigint,true);
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000002',true);
select public.answer_regular_ride(current_setting('test.plan')::bigint,'accepted');
do $$begin
assert not has_function_privilege('authenticated','public.ordinary_regular_leg_action(bigint,text,text)','execute');
assert not has_table_privilege('authenticated','public.school_codes','select');
assert not has_table_privilege('authenticated','public.school_driver_checks','select');
assert not has_table_privilege('authenticated','public.school_arrangements','select');
begin perform public.regular_leg_action(current_setting('test.leg')::bigint,'arrive');raise exception 'regular route allowed' using errcode='XX000';exception when raise_exception then null;end;
end$$;
reset role;
update public.regular_legs set departure=now()+case when return_leg then interval '1 minute' else interval '0' end where id in(current_setting('test.leg')::bigint,current_setting('test.return')::bigint);
set local role authenticated;

select public.school_vehicle_position(current_setting('test.leg')::bigint,'publish',8.45,-13.1);
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000001',true);
do $$begin assert public.school_vehicle_position(current_setting('test.leg')::bigint,'read')->>'lat'='8.45';
begin perform public.school_vehicle_position(current_setting('test.leg')::bigint,'publish',8.4,-13.1);raise exception 'guardian published' using errcode='XX000';exception when raise_exception then null;end;
assert not has_table_privilege('authenticated','public.school_vehicle_fixes','select');end$$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000005',true);
do $$begin begin perform public.school_vehicle_position(current_setting('test.leg')::bigint,'read');raise exception 'unassigned read' using errcode='XX000';exception when no_data_found then null;end;end$$;
reset role;
update public.regular_legs set state='complete' where id=current_setting('test.leg')::bigint;
do $$begin assert not exists(select from public.school_vehicle_fixes);end$$;
rollback;

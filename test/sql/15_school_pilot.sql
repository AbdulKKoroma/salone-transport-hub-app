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
do $$declare leg bigint;d text:='77000000-0000-0000-0000-000000000002';g text:='77000000-0000-0000-0000-000000000001';s text:='77000000-0000-0000-0000-000000000003';outbound boolean;code text;
begin
foreach outbound in array array[true,false] loop
 leg:=current_setting(case when outbound then 'test.leg' else 'test.return' end)::bigint;
 perform set_config('request.jwt.claim.sub',d,true);perform public.school_handover(leg,'arrive');
 perform set_config('request.jwt.claim.sub',case when outbound then s else g end,true);
 begin perform public.school_handover(leg,'code');raise exception 'wrong collector code' using errcode='XX000';exception when raise_exception then null;end;
 perform set_config('request.jwt.claim.sub',case when outbound then g else s end,true);code:=public.school_handover(leg,'code');
 perform set_config('request.jwt.claim.sub',d,true);assert public.school_handover(leg,'verify','bad')='Incorrect handover code.';
 assert public.school_handover(leg,'verify',code)='pickup verified';perform public.school_handover(leg,'destination');
 perform set_config('request.jwt.claim.sub',case when outbound then s else g end,true);code:=public.school_handover(leg,'code');
 perform set_config('request.jwt.claim.sub',d,true);assert public.school_handover(leg,'verify',code)='handover verified';
end loop;end$$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000005',true);
do $$begin assert not exists(select from public.school_board());end$$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000004',true);
select public.set_driver_access('77000000-0000-0000-0000-000000000002',true,'Fixture suspension');
reset role;
do $$begin assert (select state='cancelled' from public.regular_plans where id=current_setting('test.plan')::bigint);
assert not exists(select from public.school_driver_checks);assert not exists(select from public.school_codes);end$$;
rollback;

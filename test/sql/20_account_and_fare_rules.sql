begin;
\ir fixtures/mobility.inc
do $$begin
 begin
 insert into auth.users(id,raw_user_meta_data) values(gen_random_uuid(),'{"adult_account":false,"username":"youth","full_name":"Test youth","phone":"+23277000000"}');
 raise exception 'attestation missing' using errcode='XX000';exception when raise_exception then null;end;
end$$;
set local role authenticated;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000001',true);
do $$declare form jsonb:='{"pickup_anchor":"Lumley","destination_anchor":"Wilberforce","mode":"Kekeh","people":2,"free_seats":0,"currency":"NLe","rate":1,"total":24,"pay_amount":24}';code text;
begin
 begin perform public.send_ride(form||'{"total":2,"pay_amount":2}',gen_random_uuid());raise exception 'inconsistent catalog' using errcode='XX000';exception when raise_exception then null;end;
 code:=public.send_ride(form,gen_random_uuid());
 assert exists(select from public.transport_requests where request_code=code and pay_amount=24 and fare_text like 'NLe%');
end$$;
reset role;
update public.profiles set is_suspended=true,suspend_reason='Fixture' where username='mobility1';
set local role authenticated;
do $$begin assert not public.active_account();assert not exists(select from public.transport_requests);assert not exists(select from public.notifications);end$$;
rollback;

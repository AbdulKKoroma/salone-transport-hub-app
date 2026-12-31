-- Local Auth fixture provides auth.sessions(user_id,created_at).
begin;
\ir fixtures/mobility.inc
insert into auth.sessions(user_id,created_at) select '77000000-0000-0000-0000-000000000001',now() from generate_series(1,5);
do $$begin assert not has_function_privilege('authenticated','public.flag_login_bursts()','execute');
 assert public.flag_login_bursts()=1;assert public.flag_login_bursts()=0;
 assert exists(select from public.audit_logs where action='LOGIN_BURST');
 assert (select count(*)=2 from public.notifications where message like 'Multiple new%' or message like 'Unusual sign%');
end$$;
rollback;

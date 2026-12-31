begin;
insert into auth.users(id,raw_user_meta_data)
select ('10000000-0000-0000-0000-00000000000'||i)::uuid,
 jsonb_build_object('adult_account',true,'username','privacy'||i,'full_name','Privacy person','phone','+2327700011'||i)
from generate_series(1,3) i;
update public.profiles set is_suspended=true,suspend_reason='test hold' where username='privacy2';
update public.profiles set role='administrator' where username='privacy3';
set local role authenticated;
select set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000002',true);
do $$ begin
 assert public.export_my_account()->'profile'->>'username'='privacy2';
 assert not has_function_privilege('anon','public.export_my_account()','execute');
 assert not has_function_privilege('anon','public.close_my_account(text)','execute');
 begin perform public.close_my_account('DELETE'); raise exception 'missing recent sign-in accepted' using errcode='XX000'; exception when raise_exception then null;end;
 perform set_config('request.jwt.claims',jsonb_build_object('amr',jsonb_build_array(jsonb_build_object('method','password','timestamp',extract(epoch from now()))))::text,true);
 assert public.close_my_account('DELETE')='review_requested';
 assert public.close_my_account('DELETE')='review_requested';
 assert (select count(*)=1 from public.account_closure_requests);
 perform set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000003',true);
 assert (select count(*)=1 from public.account_closure_requests);
 perform set_config('request.jwt.claim.sub','10000000-0000-0000-0000-000000000001',true);
 assert not exists(select from public.account_closure_requests);
 begin perform public.close_my_account('yes'); raise exception 'bad confirmation accepted' using errcode='XX000'; exception when raise_exception then null;end;
 assert public.close_my_account('DELETE')='deleted';
end $$;
reset role;
do $$ begin assert not exists(select from auth.users where id='10000000-0000-0000-0000-000000000001');end $$;
rollback;

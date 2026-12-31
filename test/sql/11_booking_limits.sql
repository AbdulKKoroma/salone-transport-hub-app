begin;
insert into auth.users(id,raw_user_meta_data) values ('20000000-0000-0000-0000-000000000001','{"adult_account":true,"username":"rateuser","full_name":"Rate User","phone":"+23277000888"}');
set local role authenticated;
select set_config('request.jwt.claim.sub','20000000-0000-0000-0000-000000000001',true);
do $$ declare payload jsonb; key uuid:=gen_random_uuid(); code text;
begin
 select jsonb_build_object('mode','Kekeh','people',1,'free_seats',0,'pickup_anchor',a.name,'destination_anchor',b.name,
 'pickup',a.name,'destination',b.name,'currency','NLe','rate',1,'pay_amount',12,'total',12) into payload
 from public.places a,public.places b where a.name='Lumley' and b.name='Wilberforce';
 begin perform public.send_ride(payload||'{"currency":"USD"}',gen_random_uuid()); raise exception 'accepted currency' using errcode='XX000'; exception when raise_exception then null;end;
 begin perform public.send_ride(payload||'{"pay_amount":1}',gen_random_uuid()); raise exception 'accepted mismatched total' using errcode='XX000'; exception when raise_exception then null;end;
 code:=public.send_ride(payload,key); assert code=public.send_ride(payload,key);
 for i in 1..4 loop perform public.send_ride(payload,gen_random_uuid());end loop;
 begin perform public.send_ride(payload,gen_random_uuid()); raise exception 'missed limit' using errcode='XX000';exception when raise_exception then null;end;
 assert code=public.send_ride(payload,key);
end $$;
rollback;

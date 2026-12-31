begin;
\ir fixtures/mobility.inc
insert into public.profile_photos select id,'legacy thumbnail fixture' from public.profiles where username='mobility2';
insert into public.notifications(recipient_id,message) select id,'Test update' from public.profiles where username='mobility1';
set local role authenticated;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000001',true);
do $$ begin
 assert public.profile_photo('mobility2') is null;
 assert not has_table_privilege('authenticated','public.device_alerts','select');
 assert not has_function_privilege('authenticated','public.store_checked_portrait(uuid,text)','execute');
 assert not has_function_privilege('authenticated','public.device_alert_targets(bigint)','execute');
 perform public.register_device_alert(repeat('fixture-device',6));
 perform public.register_device_alert(repeat('fixture-device',6));
 begin perform public.save_photo('non-image');raise exception 'unexpected acceptance' using errcode='XX000';exception when raise_exception then null;end;
end $$;
reset role;
do $$begin assert (select count(*)=1 from public.device_alert_targets((select max(notification_id) from public.notifications where message='Test update')));end$$;
select set_config('request.jwt.claim.sub','',true);
insert into public.transport_requests(request_id,passenger_id,driver_id,pickup_place_id,destination_place_id,pickup_label,mode_name,people,status,pay_amount)
 overriding system value select 970099,passenger_id,driver_id,1,2,'Fixture pickup','Kekeh',1,'confirmed',12 from public.transport_requests where request_id=970001;
set local role authenticated;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000001',true);
do $$begin assert public.profile_photo('mobility2') is not null;perform public.disable_device_alert(repeat('fixture-device',6));end$$;
select set_config('request.jwt.claim.sub','77000000-0000-0000-0000-000000000005',true);
do $$begin assert public.profile_photo('mobility2') is null;end$$;
reset role;
do $$begin assert not exists(select from public.device_alerts);end$$;
rollback;

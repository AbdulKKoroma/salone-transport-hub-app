insert into auth.users(id,raw_user_meta_data) select ('77000000-0000-0000-0000-00000000000'||i)::uuid,jsonb_build_object('adult_account',true,'username','mobility'||i,'full_name','Test Adult '||i,'phone','+2327700300'||i) from generate_series(1,5)i;
update public.profiles set role='driver' where username='mobility2';
update public.profiles set role='administrator' where username='mobility4';
insert into public.drivers(profile_id,driver_type,vehicle_description,plate_number,is_verified,verified_at) values('77000000-0000-0000-0000-000000000002','Kekeh','Fixture Kekeh','FIXTURE-770',true,now());
insert into public.transport_requests(request_id,passenger_id,driver_id,pickup_place_id,destination_place_id,pickup_label,mode_name,people,status,completed_at,pay_currency,pay_amount,fare_total_nle) overriding system value values(970001,'77000000-0000-0000-0000-000000000001','77000000-0000-0000-0000-000000000002',1,2,'Test landmark','Kekeh',2,'completed',now(),'NLe',24,24);

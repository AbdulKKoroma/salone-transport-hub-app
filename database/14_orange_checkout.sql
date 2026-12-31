begin;
-- Provider credentials and order tokens are never readable by app users.
create table public.orange_orders (
 ride bigint primary key references public.transport_requests on delete restrict,
 order_ref uuid not null unique default gen_random_uuid(), amount numeric(12,2) not null check(amount>0),
 state text not null check(state in ('creating','pending','paid','failed')),
 provider_token text, notification_token text unique, checkout_url text, created_at timestamptz not null default now()
);
alter table public.orange_orders enable row level security;
revoke all on public.orange_orders from public,anon,authenticated;
-- Only a deployed Edge Function with server credentials may call these RPCs.
create function public.orange_order_state(target bigint,owner uuid,create_order boolean,max_amount int)
returns jsonb language plpgsql security definer set search_path='' as $$
declare r public.transport_requests%rowtype;o public.orange_orders%rowtype;fresh boolean:=false;
begin
 if current_setting('role',true) is distinct from 'service_role' then raise exception 'Server access required.';end if;
 select * into strict r from public.transport_requests where request_id=target and passenger_id=owner and status='completed' for update;
 if not exists(select from public.profiles where id=owner and role='passenger' and not is_suspended) then raise exception 'Active passenger required.';end if;
 select * into o from public.orange_orders where ride=target;
 if o.ride is null and create_order then
   if exists(select from public.payments where request_id=target) or r.pay_currency<>'NLe' or r.pay_amount is null or r.pay_amount<=0 or max_amount is null or r.pay_amount>max_amount or r.pay_amount::text in('NaN','Infinity') or r.pay_amount<>trunc(r.pay_amount) then raise exception 'Checkout needs an unpaid, whole-leone trip fare.';end if;
   insert into public.orange_orders(ride,amount,state) values(target,r.pay_amount,'creating') returning * into o;fresh:=true;
 end if;
 if o.ride is null then return null;end if;
 return to_jsonb(o)||jsonb_build_object('fresh',fresh);
end $$;
create function public.orange_apply_result(ref uuid,operation text,token text default null,url text default null,notification_secret text default null)
returns void language plpgsql security definer set search_path='' as $$
declare o public.orange_orders%rowtype;r public.transport_requests%rowtype;
begin
 if current_setting('role',true) is distinct from 'service_role' then raise exception 'Server access required.';end if;
 select * into strict o from public.orange_orders where order_ref=ref;
 select * into strict r from public.transport_requests where request_id=o.ride and status='completed' for update;
 select * into strict o from public.orange_orders where order_ref=ref for update;
 -- A delayed verification of funds already collected must survive account suspension.
 if operation='pending' and o.state='creating' and length(token) between 1 and 1024 and length(notification_secret) between 8 and 512 and length(url) between 10 and 4096 and url like 'https://%' then
   update public.orange_orders set state='pending',provider_token=token,notification_token=notification_secret,checkout_url=url where ride=o.ride;
 elsif operation='failed' and o.state='pending' and token=o.provider_token then
   update public.orange_orders set state='failed',checkout_url=null where ride=o.ride;
 elsif operation='paid' and o.state='paid' then return;
 elsif operation='paid' and o.state='pending' and token=o.provider_token then
   update public.orange_orders set state='paid',checkout_url=null where ride=o.ride;
   insert into public.payments(request_id,method,currency,amount,status,confirmed_at)
   values(o.ride,'Orange Money','NLe',o.amount,'received by merchant',now());
   insert into public.notifications(recipient_id,message,request_id) select id,'Orange Money merchant receipt · '||r.request_code,r.request_id from unnest(array[r.passenger_id,r.driver_id]) id;
 else raise exception 'Order state changed. Refresh before retrying.';end if;
end $$;
create function public.orange_callback_order(callback_token text) returns jsonb
language plpgsql security definer set search_path='' as $$
begin
 if current_setting('role',true) is distinct from 'service_role' or length(callback_token) not between 8 and 512 then raise exception 'Server callback required.';end if;
 return (select to_jsonb(o)-'notification_token' from public.orange_orders o where o.notification_token=callback_token and state='pending');
end $$;
revoke all on function public.orange_callback_order(text) from public,anon,authenticated;
grant execute on function public.orange_callback_order(text) to service_role;
create function public.guard_orange_collection() returns trigger language plpgsql security definer set search_path='' as $$
declare current_state text;
begin
 perform 1 from public.transport_requests where request_id=new.request_id for update;
 select state into current_state from public.orange_orders where ride=new.request_id;
 if current_state in('creating','pending','paid') and not(current_setting('role',true)='service_role' and current_state='paid' and new.status='received by merchant') then
 raise exception 'Orange Money checkout is active for this ride. Check its status before reporting another payment.';end if;
 return new;
end $$;
create trigger guard_orange_collection before insert on public.payments for each row execute function public.guard_orange_collection();
revoke all on function public.orange_order_state(bigint,uuid,boolean,int),public.orange_apply_result(uuid,text,text,text,text),public.guard_orange_collection() from public,anon,authenticated;
grant execute on function public.orange_order_state(bigint,uuid,boolean,int),public.orange_apply_result(uuid,text,text,text,text) to service_role;
notify pgrst,'reload schema';
commit;

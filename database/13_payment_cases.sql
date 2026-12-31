begin;
create table public.payment_cases(
 id bigint generated always as identity primary key,
 ride bigint not null references public.transport_requests on delete cascade,
 reported_method text not null,reported_amount numeric(12,2) not null,
 raised_by uuid not null references public.profiles, reason text not null check(length(reason) between 3 and 300),
 opened timestamptz not null default now(), outcome text check(outcome in ('received','unpaid')),
 decision text, resolved_by uuid references public.profiles, resolved timestamptz);
create unique index one_open_payment_case on public.payment_cases(ride) where outcome is null;
alter table public.payment_cases enable row level security;
revoke all on public.payment_cases from public,anon,authenticated;
grant select on public.payment_cases to authenticated;
create policy case_participants on public.payment_cases for select to authenticated using(
 public.is_active_admin() or (exists(select from public.profiles where id=auth.uid() and not is_suspended) and exists(select from public.transport_requests r where r.request_id=ride and auth.uid() in(r.driver_id,r.passenger_id))));
create function public.open_payment_case(target bigint,explanation text) returns void language plpgsql security definer set search_path='' as $$
declare r public.transport_requests%rowtype;pay public.payments%rowtype;
begin
 select * into strict r from public.transport_requests where request_id=target and driver_id=auth.uid() and status='completed' for update;
 if not exists(select from public.profiles where id=auth.uid() and role='driver' and not is_suspended) or length(trim(coalesce(explanation,''))) not between 3 and 300 then raise exception 'An active driver and a short explanation are required.';end if;
 select * into strict pay from public.payments where request_id=target for update;
 if pay.status='disputed' then return;end if;
 if pay.status<>'reported; awaiting driver confirmation' then raise exception 'Only reported payments can be disputed.';end if;
 insert into public.payment_cases(ride,raised_by,reason,reported_method,reported_amount) values(target,auth.uid(),trim(explanation),pay.method,pay.amount);
 update public.payments set status='disputed' where request_id=target;
 insert into public.notifications(recipient_id,message,request_id) values(r.passenger_id,'Payment under review · '||r.request_code,target);
end $$;
create function public.resolve_payment_case(case_id bigint,result text,explanation text) returns void language plpgsql security definer set search_path='' as $$
declare c public.payment_cases%rowtype;r public.transport_requests%rowtype;
begin
 if not public.is_active_admin() or auth.uid() is null or result is null or result not in ('received','unpaid') or length(trim(coalesce(explanation,''))) not between 3 and 300 then raise exception 'Active admin, decision and reason required.';end if;
 select * into strict c from public.payment_cases where id=case_id for update;
 if c.outcome=result then return;end if;
 if c.outcome is not null then raise exception 'Case already resolved.';end if;
 select * into strict r from public.transport_requests where request_id=c.ride for update;
 if auth.uid() in(r.passenger_id,r.driver_id) then raise exception 'An independent administrator must review the case.';end if;
 update public.payment_cases set outcome=result,decision=trim(explanation),resolved_by=auth.uid(),resolved=now() where id=c.id;
 update public.payments set status=case result when 'received' then 'confirmed' else 'unpaid after review' end where request_id=c.ride and status='disputed';
 if not found then raise exception 'Refresh the payment record.';end if;
 insert into public.audit_logs(actor_id,action,table_name,record_id,details) values(auth.uid(),'RESOLVE','payment_cases',c.id::text,jsonb_build_object('outcome',result,'reason',trim(explanation)));
 insert into public.notifications(recipient_id,message,request_id) select recipient,'Payment review: '||result||' · '||r.request_code,c.ride from unnest(array[r.passenger_id,r.driver_id]) recipient;
end $$;
-- A later external payment may be reported after an unpaid decision.
create function public.report_replacement_payment(target bigint,choice text) returns void language plpgsql security definer set search_path='' as $$
declare r public.transport_requests%rowtype;
begin
 select * into strict r from public.transport_requests where request_id=target and passenger_id=auth.uid() and status='completed' for update;
 if choice is null or choice not in ('Cash to driver','Orange Money','Afrimoney') or not exists(select from public.profiles where id=auth.uid() and role='passenger' and not is_suspended) then raise exception 'An active passenger and a supported method are required.';end if;
 update public.payments set status='reported; awaiting driver confirmation',method=choice,paid_at=now() where request_id=target and status='unpaid after review';
 if not found then
   if exists(select from public.payments where request_id=target and method=choice and status='reported; awaiting driver confirmation') then return;end if;
   raise exception 'Refresh the payment record.';
 end if;
 insert into public.notifications(recipient_id,message,request_id) values(r.driver_id,'Updated payment reported · '||r.request_code,target);
end $$;
revoke all on function public.report_replacement_payment(bigint,text) from public,anon;
grant execute on function public.report_replacement_payment(bigint,text) to authenticated;
-- Preserve accurate attribution when either a driver or an administrator confirms.
create or replace function public.payment_status_alert() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if new.status='confirmed' and old.status is distinct from new.status then
 insert into public.notifications(recipient_id,message,request_id)
 select r.passenger_id,case when public.is_active_admin() then 'Payment confirmed after review · ' else 'Payment confirmed by your driver · ' end ||r.request_code,r.request_id from public.transport_requests r where r.request_id=new.request_id;end if;
 return new;
end $$;
revoke all on function public.open_payment_case(bigint,text), public.resolve_payment_case(bigint,text,text),public.payment_status_alert() from public,anon;
grant execute on function public.open_payment_case(bigint,text),public.resolve_payment_case(bigint,text,text) to authenticated;
notify pgrst,'reload schema';
commit;

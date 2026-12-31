begin;
-- Scheduled by a trusted server role. Monitor successful sessions; hosted Auth logs
-- and an operator alert are still required for failed sign-in attempts.
create function public.flag_login_bursts() returns integer language plpgsql security definer set search_path='' as $$
declare suspect record;alerts integer:=0;
begin
 if not pg_try_advisory_xact_lock(88551377) then return 0;end if;
 for suspect in select s.user_id,count(*) as sessions from auth.sessions s join public.profiles p on p.id=s.user_id
 where s.created_at>now()-interval '10 minutes' group by s.user_id having count(*)>=5 loop
 if not exists(select from public.audit_logs where action='LOGIN_BURST' and record_id=suspect.user_id::text and created_at>now()-interval '30 minutes') then
 insert into public.audit_logs(actor_id,action,table_name,record_id,details) values(null,'LOGIN_BURST','profiles',suspect.user_id::text,jsonb_build_object('sessions_in_ten_minutes',suspect.sessions));
 insert into public.notifications(recipient_id,message) select p.id,case when p.id=suspect.user_id then 'Multiple new sign-ins on your account. Review your account and contact support if unexpected.' else 'Unusual sign-in activity. Review the audit history.' end
 from public.profiles p where p.id=suspect.user_id or (p.role='administrator' and not p.is_suspended);
 alerts:=alerts+1;
 end if;
 end loop;return alerts;
end $$;
revoke all on function public.flag_login_bursts() from public,anon,authenticated;
grant execute on function public.flag_login_bursts() to service_role;
commit;

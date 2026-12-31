begin;
-- Preserve existing portraits. Only their owner and the other adult on an active ride can read.
create or replace function public.profile_photo(handle text) returns text
language sql stable security definer set search_path='' as $$
 select f.picture from public.profile_photos f join public.profiles p on p.id=f.owner_id
 where p.username=handle and not p.is_suspended
 and exists(select 1 from public.profiles a where a.id=auth.uid() and not a.is_suspended)
 and (p.id=auth.uid() or exists(select 1 from public.transport_requests r
 where r.status in ('awaiting_passenger','confirmed') and
 ((r.driver_id=p.id and r.passenger_id=auth.uid()) or (r.passenger_id=p.id and r.driver_id=auth.uid()))))
$$;
create or replace function public.trip_inbox() returns setof public.notifications language sql stable security definer set search_path='' as $$
 select n.* from public.notifications n where n.recipient_id=auth.uid() and exists(select from public.profiles p where p.id=auth.uid() and not p.is_suspended) and (n.message not like 'New % request · REQ-%' or exists(select 1 from public.trip_board('incoming') b where (b->>'id')::bigint=n.request_id)) order by n.notification_id desc limit 100
$$;
-- Legacy removal still works. The service-only writer receives a PNG generated from fixed-size pixels.
create or replace function public.save_photo(picture_text text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if picture_text is not null then raise exception 'Update the app to upload a photo.'; end if;
 if not exists(select 1 from public.profiles where id=auth.uid() and not is_suspended) then raise exception 'Sign in again.'; end if;
 delete from public.profile_photos where owner_id=auth.uid();
end $$;
create function public.store_checked_portrait(owner uuid, picture_text text) returns void
language plpgsql security definer set search_path='' as $$
begin
 if not exists(select 1 from public.profiles where id=owner and not is_suspended for share) or
 picture_text is null or length(picture_text) not between 30 and 100000 or left(picture_text,8)<>'iVBORw0K' then raise exception 'Invalid portrait'; end if;
 insert into public.profile_photos values(owner,picture_text) on conflict(owner_id) do update set picture=excluded.picture;
end $$;
revoke all on function public.store_checked_portrait(uuid,text) from public,anon,authenticated;
grant execute on function public.store_checked_portrait(uuid,text) to service_role;

create table public.device_alerts(
 token text primary key check(length(token) between 40 and 4096),
 owner_id uuid not null references public.profiles on delete cascade,
 updated_at timestamptz not null default now()
);
create index device_alert_owner on public.device_alerts(owner_id);
alter table public.device_alerts enable row level security;
revoke all on public.device_alerts from public,anon,authenticated;
create function public.register_device_alert(device_token text) returns void language plpgsql security definer set search_path='' as $$
begin
 perform 1 from public.profiles where id=auth.uid() and not is_suspended for update;
 if not found or device_token is null or length(device_token) not between 40 and 4096 or device_token ~ '[[:space:]]' then raise exception 'Unavailable'; end if;
 if exists(select 1 from public.device_alerts where token=device_token and owner_id=auth.uid()) then
 update public.device_alerts set updated_at=now() where token=device_token and owner_id=auth.uid();return; end if;
 if (select count(*) from public.device_alerts where owner_id=auth.uid() and updated_at>now()-interval '30 days')>=10 then raise exception 'Device limit reached'; end if;
 insert into public.device_alerts values(device_token,auth.uid(),now()) on conflict(token) do update set owner_id=excluded.owner_id,updated_at=now();
end $$;
create function public.disable_device_alert(device_token text) returns void language sql security definer set search_path='' as $$
 delete from public.device_alerts where owner_id=auth.uid() and token=device_token
$$;
create function public.device_alert_targets(event_id bigint) returns table(token text,owner_id uuid)
language sql stable security definer set search_path='' as $$
 select d.token,d.owner_id from public.notifications n join public.device_alerts d on d.owner_id=n.recipient_id
 join public.profiles p on p.id=d.owner_id where n.notification_id=event_id and not n.is_read
 and not p.is_suspended and n.created_at>now()-interval '15 minutes' and d.updated_at>now()-interval '30 days'
$$;
revoke all on function public.register_device_alert(text), public.disable_device_alert(text),public.device_alert_targets(bigint) from public,anon,authenticated;
grant execute on function public.register_device_alert(text), public.disable_device_alert(text) to authenticated;
grant execute on function public.device_alert_targets(bigint) to service_role;
do $$ begin
 if exists (select 1 from pg_publication where pubname='supabase_realtime') and not exists
 (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='notifications') then
 alter publication supabase_realtime add table public.notifications;
 end if;
end $$;
notify pgrst,'reload schema';
commit;

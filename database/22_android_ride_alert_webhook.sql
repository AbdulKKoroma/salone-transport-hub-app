-- Record of the SQL installed on salone-transport-hub. Already installed there.
-- For another project, set the endpoint to that project's deployed sender first.
-- Requires pg_net and a Vault entry matching the sender's ALERT_HOOK_SECRET.
begin;

do $$
begin
  if not exists (
    select 1 from vault.decrypted_secrets
    where name = 'salone_alert_hook_secret' and length(decrypted_secret) >= 32
  ) then
    raise exception 'Missing or incomplete Vault secret: salone_alert_hook_secret';
  end if;
end;
$$;

create function public.send_android_ride_alert()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  hook_secret text;
begin
  select decrypted_secret into strict hook_secret
  from vault.decrypted_secrets
  where name = 'salone_alert_hook_secret';

  perform net.http_post(
    url := 'https://gnmxhrcuubnadwekmfls.supabase.co/functions/v1/send-device-alert',
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-salone-hook', hook_secret),
    body := jsonb_build_object(
      'type', 'INSERT', 'schema', 'public', 'table', 'notifications',
      'record', jsonb_build_object('notification_id', new.notification_id)
    ),
    timeout_milliseconds := 15000
  );
  return new;
exception when others then
  raise warning 'Could not queue Android alert for notification %', new.notification_id;
  return new;
end;
$$;

revoke all on function public.send_android_ride_alert() from public, anon, authenticated;

create trigger send_android_ride_alert
after insert on public.notifications
for each row execute function public.send_android_ride_alert();

commit;

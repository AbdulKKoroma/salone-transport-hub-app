begin;
-- Column-level INSERT grants from 04/06 also allow writes outside send_ride.
create function public.guard_exhibition_booking() returns trigger
language plpgsql security definer set search_path='' as $$
declare owner uuid:=auth.uid();
begin
  -- Owner-side imports/fixtures have no API identity; production API callers do.
  if owner is null and current_setting('role',true) not in ('authenticated','anon') then return new; end if;
  if owner is null or new.passenger_id is distinct from owner then raise exception 'Sign in as the requesting passenger.'; end if;
  perform 1 from public.profiles where id=owner and role='passenger' and not is_suspended for update;
  if not found then raise exception 'An active passenger account is required.'; end if;
  if new.status <> 'pending' or new.driver_id is not null then raise exception 'New requests must be unassigned.'; end if;
  if new.pay_currency is distinct from 'NLe' or coalesce(new.pay_rate_nle,1)<>1
     or new.pay_amount is distinct from new.fare_total_nle or
     new.pay_amount::text in ('NaN','Infinity','-Infinity') then
    raise exception 'Refresh the fare and submit the amount in leones.';
  end if;
  if greatest(length(new.pickup_label),length(new.destination_label))>160 or length(new.fare_text)>500 then
    raise exception 'Shorten the route label or fare description.';
  end if;
  if (select count(*) from public.transport_requests where passenger_id=owner and created_at>now()-interval '1 minute'
      and (new.submission_key is null or submission_key is distinct from new.submission_key))>=5 then
    raise exception 'You have requested several rides. Wait a minute before trying again.';
  end if;
  return new;
end $$;
revoke all on function public.guard_exhibition_booking() from public,anon,authenticated;
create trigger guard_exhibition_booking before insert on public.transport_requests
for each row execute function public.guard_exhibition_booking();
create index if not exists journey_fixes_observed_idx on public.journey_fixes(observed_at);
create index if not exists notifications_recent_idx on public.notifications(recipient_id,notification_id desc);
commit;

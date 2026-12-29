create or replace function public.notify_medo_call_push()
returns trigger
language plpgsql
security definer
set search_path = ''
as $function$
declare
  hook text;
begin
  if new.event_type <> 'offer' then
    return new;
  end if;

  select decrypted_secret into hook
  from vault.decrypted_secrets
  where name = 'medo_push_hook_secret';

  if hook is null then
    raise warning 'MEDO push hook secret missing';
    return new;
  end if;

  perform net.http_post(
    url := 'https://gxdqvzrredijqnsqinna.supabase.co/functions/v1/medo-push-send',
    headers := jsonb_build_object('Content-Type','application/json','x-medo-hook',hook),
    body := jsonb_build_object(
      'id', new.id,
      'sender_id', new.from_id,
      'receiver_id', new.receiver_id,
      'call_id', new.call_id,
      'type', 'incoming_call'
    ),
    timeout_milliseconds := 5000
  );
  return new;
end;
$function$;

drop trigger if exists medo_call_push_after_insert on public.medo_call_signals;
create trigger medo_call_push_after_insert
after insert on public.medo_call_signals
for each row
when (new.event_type = 'offer')
execute function public.notify_medo_call_push();

revoke all on function public.notify_medo_call_push() from public, anon, authenticated;

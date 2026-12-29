alter table public.medo_user_settings
  add column if not exists call_ringtone text not null default 'classic';
alter table public.medo_user_settings
  add column if not exists notification_tone text not null default 'soft';

do $$
begin
  if not exists (select 1 from pg_constraint where conname='medo_user_settings_call_ringtone_check') then
    alter table public.medo_user_settings
      add constraint medo_user_settings_call_ringtone_check
      check (call_ringtone in ('classic','soft','bright'));
  end if;
  if not exists (select 1 from pg_constraint where conname='medo_user_settings_notification_tone_check') then
    alter table public.medo_user_settings
      add constraint medo_user_settings_notification_tone_check
      check (notification_tone in ('classic','soft','bright'));
  end if;
end $$;
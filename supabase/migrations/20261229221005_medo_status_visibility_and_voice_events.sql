drop policy if exists "viewers read their status recipient entry" on public.medo_status_recipients;
create policy "viewers read their status recipient entry" on public.medo_status_recipients for select to authenticated using(viewer_id=(select auth.uid()));
drop policy if exists "MEDO friends read active statuses" on public.medo_statuses;
create policy "MEDO friends read active statuses" on public.medo_statuses for select to authenticated using(
 expires_at>now() and (
   user_id=(select auth.uid())
   or (
     not exists(select 1 from public.medo_user_blocks b
       where (b.user_id=(select auth.uid()) and b.blocked_user_id=medo_statuses.user_id)
          or (b.user_id=medo_statuses.user_id and b.blocked_user_id=(select auth.uid())))
     and (
       (audience='friends' and exists(select 1 from public.friendships f
         where f.user_low=least((select auth.uid()),medo_statuses.user_id)
           and f.user_high=greatest((select auth.uid()),medo_statuses.user_id)))
       or (audience='selected' and exists(select 1 from public.medo_status_recipients r
         where r.status_id=medo_statuses.id and r.viewer_id=(select auth.uid())))
     )
   )
 )
);
alter table public.medo_voice_room_signals drop constraint if exists medo_voice_room_signals_event_type_check;
alter table public.medo_voice_room_signals add constraint medo_voice_room_signals_event_type_check check(event_type in ('offer','answer','ice','end','reject','join','leave'));

create schema if not exists private;
create or replace function private.medo_is_voice_room_member(p_room_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
 select exists(select 1 from public.medo_voice_room_participants p
 where p.room_id=p_room_id and p.user_id=(select auth.uid()) and p.left_at is null)
$$;
create or replace function private.medo_voice_room_has_user(p_room_id uuid,p_user_id uuid)
returns boolean language sql stable security definer set search_path = ''
as $$
 select private.medo_is_voice_room_member(p_room_id) and exists(
  select 1 from public.medo_voice_room_participants p
  where p.room_id=p_room_id and p.user_id=p_user_id and p.left_at is null
 )
$$;
revoke all on function private.medo_is_voice_room_member(uuid) from public, anon;
revoke all on function private.medo_voice_room_has_user(uuid,uuid) from public, anon;
grant usage on schema private to authenticated;
grant execute on function private.medo_is_voice_room_member(uuid) to authenticated;
grant execute on function private.medo_voice_room_has_user(uuid,uuid) to authenticated;
drop policy if exists "voice room participants read rooms" on public.medo_voice_rooms;
create policy "voice room participants read rooms" on public.medo_voice_rooms for select to authenticated using(owner_id=(select auth.uid()) or private.medo_is_voice_room_member(id));
drop policy if exists "voice room participants read membership" on public.medo_voice_room_participants;
create policy "voice room participants read membership" on public.medo_voice_room_participants for select to authenticated using(invited_by=(select auth.uid()) or private.medo_is_voice_room_member(room_id));
drop policy if exists "room owners invite friends" on public.medo_voice_room_participants;
create policy "room owners invite friends" on public.medo_voice_room_participants for insert to authenticated with check(
 invited_by=(select auth.uid()) and exists(select 1 from public.medo_voice_rooms r where r.id=room_id and r.owner_id=(select auth.uid()))
 and (user_id=(select auth.uid()) or exists(select 1 from public.friendships f where f.user_low=least((select auth.uid()),user_id) and f.user_high=greatest((select auth.uid()),user_id)))
);
drop policy if exists "voice room members read signals" on public.medo_voice_room_signals;
create policy "voice room members read signals" on public.medo_voice_room_signals for select to authenticated using(private.medo_is_voice_room_member(room_id) and (select auth.uid()) in (from_id,to_id));
drop policy if exists "voice room members send signals" on public.medo_voice_room_signals;
create policy "voice room members send signals" on public.medo_voice_room_signals for insert to authenticated with check(from_id=(select auth.uid()) and from_id<>to_id and private.medo_voice_room_has_user(room_id,to_id));

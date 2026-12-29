-- MEDO chat media and unread message support
alter table public.messages add column if not exists read_at timestamptz;
alter table public.messages drop constraint if exists messages_media_type_check;
alter table public.messages add constraint messages_media_type_check check (media_type is null or media_type in ('image','video','audio'));
alter table public.medo_statuses drop constraint if exists medo_statuses_media_type_check;
alter table public.medo_statuses add constraint medo_statuses_media_type_check check (media_type is null or media_type in ('image','video'));

create or replace function public.medo_mark_messages_read(friend_id uuid)
returns void language plpgsql security definer set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or friend_id is null or friend_id = auth.uid() then raise exception 'Invalid conversation'; end if;
  if not exists (select 1 from public.friendships f where f.user_low=least(auth.uid(),friend_id) and f.user_high=greatest(auth.uid(),friend_id)) then raise exception 'Conversation is not available'; end if;
  update public.messages set read_at=coalesce(read_at,now()) where receiver_id=auth.uid() and sender_id=friend_id and read_at is null;
end;
$$;
revoke all on function public.medo_mark_messages_read(uuid) from public, anon;
grant execute on function public.medo_mark_messages_read(uuid) to authenticated;

create or replace function public.medo_remove_friend(friend_id uuid)
returns void language plpgsql security definer set search_path = public, pg_temp
as $$
begin
  if auth.uid() is null or friend_id is null or friend_id = auth.uid() then raise exception 'Invalid friend'; end if;
  delete from public.friendships where user_low=least(auth.uid(),friend_id) and user_high=greatest(auth.uid(),friend_id);
  if not found then raise exception 'Friendship not found'; end if;
  update public.friend_requests set status='rejected',updated_at=now()
  where status='accepted' and ((sender_id=auth.uid() and receiver_id=friend_id) or (sender_id=friend_id and receiver_id=auth.uid()));
end;
$$;
revoke all on function public.medo_remove_friend(uuid) from public, anon;
grant execute on function public.medo_remove_friend(uuid) to authenticated;

drop policy if exists "users restart rejected requests" on public.friend_requests;
create policy "users restart rejected requests" on public.friend_requests for update to authenticated
using ((select auth.uid()) in (sender_id,receiver_id) and status='rejected')
with check ((select auth.uid())=sender_id and status='pending');

update storage.buckets set allowed_mime_types=array[
'image/jpeg','image/png','image/webp','image/gif','video/mp4','video/webm','video/quicktime','video/3gpp','video/x-m4v',
'audio/mpeg','audio/mp4','audio/aac','audio/wav','audio/x-wav','audio/ogg','audio/webm','audio/3gpp','audio/x-m4a','audio/mp4a-latm'
] where id='medo-avatars';

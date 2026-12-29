alter table public.messages drop constraint if exists messages_media_type_check;
alter table public.messages add constraint messages_media_type_check
check(media_type is null or media_type = any(array['image'::text,'video'::text,'audio'::text,'file'::text,'sticker'::text]));

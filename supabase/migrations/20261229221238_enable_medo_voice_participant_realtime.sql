do $$ begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='medo_voice_room_participants') then
  alter publication supabase_realtime add table public.medo_voice_room_participants;
 end if;
end $$;

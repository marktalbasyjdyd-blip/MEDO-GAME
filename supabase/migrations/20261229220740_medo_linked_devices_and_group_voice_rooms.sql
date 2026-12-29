create table if not exists public.medo_linked_devices (
 user_id uuid not null references auth.users(id) on delete cascade,
 device_id text not null,
 device_name text not null default 'جهاز غير معروف',
 platform text not null default 'web' check(platform in ('web','android','windows','ios','other')),
 last_seen_at timestamptz not null default now(),
 revoked_at timestamptz,
 created_at timestamptz not null default now(),
 primary key(user_id,device_id)
);
alter table public.medo_linked_devices enable row level security;

create table if not exists public.medo_voice_rooms (
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users(id) on delete cascade,
 status text not null default 'ringing' check(status in ('ringing','active','ended')),
 created_at timestamptz not null default now(),
 ended_at timestamptz
);
create table if not exists public.medo_voice_room_participants (
 room_id uuid not null references public.medo_voice_rooms(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 invited_by uuid not null references auth.users(id) on delete cascade,
 joined_at timestamptz,
 left_at timestamptz,
 primary key(room_id,user_id)
);
create table if not exists public.medo_voice_room_signals (
 id uuid primary key default gen_random_uuid(),
 room_id uuid not null references public.medo_voice_rooms(id) on delete cascade,
 from_id uuid not null references auth.users(id) on delete cascade,
 to_id uuid not null references auth.users(id) on delete cascade,
 event_type text not null check(event_type in ('offer','answer','ice','end','reject')),
 payload jsonb,
 created_at timestamptz not null default now()
);
create index if not exists medo_voice_room_signals_target_idx on public.medo_voice_room_signals(to_id,created_at desc);

alter table public.medo_voice_rooms enable row level security;
alter table public.medo_voice_room_participants enable row level security;
alter table public.medo_voice_room_signals enable row level security;
create policy "users read own linked devices" on public.medo_linked_devices for select to authenticated using(user_id=(select auth.uid()));
create policy "users register own linked devices" on public.medo_linked_devices for insert to authenticated with check(user_id=(select auth.uid()));
create policy "users update own linked devices" on public.medo_linked_devices for update to authenticated using(user_id=(select auth.uid())) with check(user_id=(select auth.uid()));

create policy "voice room participants read rooms" on public.medo_voice_rooms for select to authenticated using(exists(select 1 from public.medo_voice_room_participants p where p.room_id=id and p.user_id=(select auth.uid())));
create policy "users create own voice rooms" on public.medo_voice_rooms for insert to authenticated with check(owner_id=(select auth.uid()));
create policy "room owner updates voice rooms" on public.medo_voice_rooms for update to authenticated using(owner_id=(select auth.uid())) with check(owner_id=(select auth.uid()));

create policy "voice room participants read membership" on public.medo_voice_room_participants for select to authenticated using(user_id=(select auth.uid()) or invited_by=(select auth.uid()) or exists(select 1 from public.medo_voice_rooms r where r.id=room_id and r.owner_id=(select auth.uid())));
create policy "room owners invite friends" on public.medo_voice_room_participants for insert to authenticated with check(
 invited_by=(select auth.uid()) and exists(select 1 from public.medo_voice_rooms r where r.id=room_id and r.owner_id=(select auth.uid()))
 and (user_id=(select auth.uid()) or exists(select 1 from public.friendships f where f.user_low=least((select auth.uid()),user_id) and f.user_high=greatest((select auth.uid()),user_id)))
);
create policy "participants update own membership" on public.medo_voice_room_participants for update to authenticated using(user_id=(select auth.uid()) or invited_by=(select auth.uid())) with check(user_id=(select auth.uid()) or invited_by=(select auth.uid()));

create policy "voice room members read signals" on public.medo_voice_room_signals for select to authenticated using(
 (select auth.uid()) in (from_id,to_id)
 and exists(select 1 from public.medo_voice_room_participants a where a.room_id=medo_voice_room_signals.room_id and a.user_id=from_id)
 and exists(select 1 from public.medo_voice_room_participants b where b.room_id=medo_voice_room_signals.room_id and b.user_id=to_id)
);
create policy "voice room members send signals" on public.medo_voice_room_signals for insert to authenticated with check(
 from_id=(select auth.uid()) and from_id<>to_id
 and exists(select 1 from public.medo_voice_room_participants a where a.room_id=medo_voice_room_signals.room_id and a.user_id=from_id)
 and exists(select 1 from public.medo_voice_room_participants b where b.room_id=medo_voice_room_signals.room_id and b.user_id=to_id)
);
alter table public.medo_voice_room_signals replica identity full;
do $$ begin
 if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='medo_voice_room_signals') then
  alter publication supabase_realtime add table public.medo_voice_room_signals;
 end if;
end $$;
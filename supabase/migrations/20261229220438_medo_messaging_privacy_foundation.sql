-- Additive MEDO messaging and privacy foundation. Existing records remain intact.
alter table public.messages
  add column if not exists edited_at timestamptz,
  add column if not exists reply_to_id uuid references public.messages(id) on delete set null,
  add column if not exists forwarded_from_id uuid references public.messages(id) on delete set null;

create table if not exists public.medo_message_reactions (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  emoji text not null check (char_length(emoji) between 1 and 32),
  created_at timestamptz not null default now(),
  unique(message_id,user_id,emoji)
);
alter table public.medo_message_reactions enable row level security;
create policy "participants read message reactions" on public.medo_message_reactions for select to authenticated using (exists(select 1 from public.messages m where m.id=message_id and (select auth.uid()) in (m.sender_id,m.receiver_id)));
create policy "participants add own message reactions" on public.medo_message_reactions for insert to authenticated with check (user_id=(select auth.uid()) and exists(select 1 from public.messages m where m.id=message_id and (select auth.uid()) in (m.sender_id,m.receiver_id)));
create policy "users remove own message reactions" on public.medo_message_reactions for delete to authenticated using (user_id=(select auth.uid()));

create table if not exists public.medo_pinned_messages (
  message_id uuid not null references public.messages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(message_id,user_id)
);
alter table public.medo_pinned_messages enable row level security;
create policy "users read own pinned messages" on public.medo_pinned_messages for select to authenticated using (user_id=(select auth.uid()));
create policy "users pin messages in own chats" on public.medo_pinned_messages for insert to authenticated with check (user_id=(select auth.uid()) and exists(select 1 from public.messages m where m.id=message_id and (select auth.uid()) in (m.sender_id,m.receiver_id)));
create policy "users unpin own messages" on public.medo_pinned_messages for delete to authenticated using (user_id=(select auth.uid()));

create table if not exists public.medo_pinned_chats (
  user_id uuid not null references auth.users(id) on delete cascade,
  friend_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id,friend_id),
  check(user_id<>friend_id)
);
alter table public.medo_pinned_chats enable row level security;
create policy "users manage own pinned chats" on public.medo_pinned_chats for all to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()) and exists(select 1 from public.friendships f where f.user_low=least(user_id,friend_id) and f.user_high=greatest(user_id,friend_id)));

create table if not exists public.medo_user_blocks (
  user_id uuid not null references auth.users(id) on delete cascade,
  blocked_user_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(user_id,blocked_user_id),
  check(user_id<>blocked_user_id)
);
alter table public.medo_user_blocks enable row level security;
create policy "users manage own blocks" on public.medo_user_blocks for all to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));

create table if not exists public.medo_user_reports (
  id uuid primary key default gen_random_uuid(),
  reporter_id uuid not null references auth.users(id) on delete cascade,
  reported_user_id uuid not null references auth.users(id) on delete cascade,
  message_id uuid references public.messages(id) on delete set null,
  reason text not null check (char_length(trim(reason)) between 3 and 1000),
  created_at timestamptz not null default now(),
  check(reporter_id<>reported_user_id)
);
alter table public.medo_user_reports enable row level security;
create policy "users submit own reports" on public.medo_user_reports for insert to authenticated with check (reporter_id=(select auth.uid()));
create policy "users read own reports" on public.medo_user_reports for select to authenticated using (reporter_id=(select auth.uid()));

create table if not exists public.medo_user_settings (
  user_id uuid primary key references auth.users(id) on delete cascade,
  theme text not null default 'system' check(theme in ('light','dark','system')),
  notifications_enabled boolean not null default true,
  notification_sound boolean not null default true,
  ringtone text not null default 'default',
  updated_at timestamptz not null default now()
);
alter table public.medo_user_settings enable row level security;
create policy "users manage own settings" on public.medo_user_settings for all to authenticated using (user_id=(select auth.uid())) with check (user_id=(select auth.uid()));

alter table public.medo_statuses add column if not exists audience text not null default 'friends' check(audience in ('friends','selected'));
create table if not exists public.medo_status_recipients (
  status_id uuid not null references public.medo_statuses(id) on delete cascade,
  viewer_id uuid not null references auth.users(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key(status_id,viewer_id)
);
alter table public.medo_status_recipients enable row level security;
create policy "status owners manage selected recipients" on public.medo_status_recipients for all to authenticated
using (exists(select 1 from public.medo_statuses s where s.id=status_id and s.user_id=(select auth.uid())))
with check (exists(select 1 from public.medo_statuses s where s.id=status_id and s.user_id=(select auth.uid())) and exists(select 1 from public.friendships f join public.medo_statuses s on s.id=status_id where s.user_id=(select auth.uid()) and f.user_low=least(s.user_id,viewer_id) and f.user_high=greatest(s.user_id,viewer_id)));

drop policy if exists "MEDO friends read active statuses" on public.medo_statuses;
create policy "MEDO friends read active statuses" on public.medo_statuses for select to authenticated using (
 expires_at>now() and (user_id=(select auth.uid())
 or (audience='friends' and exists(select 1 from public.friendships f where f.user_low=least((select auth.uid()),medo_statuses.user_id) and f.user_high=greatest((select auth.uid()),medo_statuses.user_id)))
 or (audience='selected' and exists(select 1 from public.medo_status_recipients r where r.status_id=medo_statuses.id and r.viewer_id=(select auth.uid()))))
);

create policy "users update own messages" on public.messages for update to authenticated using (sender_id=(select auth.uid())) with check (sender_id=(select auth.uid()));
drop policy if exists "friends read messages" on public.messages;
create policy "friends read messages" on public.messages for select to authenticated using (
 (select auth.uid()) in (sender_id,receiver_id)
 and exists(select 1 from public.friendships f where f.user_low=least(messages.sender_id,messages.receiver_id) and f.user_high=greatest(messages.sender_id,messages.receiver_id))
 and not exists(select 1 from public.medo_user_blocks b where (b.user_id=messages.sender_id and b.blocked_user_id=messages.receiver_id) or (b.user_id=messages.receiver_id and b.blocked_user_id=messages.sender_id))
);
drop policy if exists "friends send messages" on public.messages;
create policy "friends send messages" on public.messages for insert to authenticated with check (
 sender_id=(select auth.uid())
 and exists(select 1 from public.friendships f where f.user_low=least(messages.sender_id,messages.receiver_id) and f.user_high=greatest(messages.sender_id,messages.receiver_id))
 and not exists(select 1 from public.medo_user_blocks b where (b.user_id=messages.sender_id and b.blocked_user_id=messages.receiver_id) or (b.user_id=messages.receiver_id and b.blocked_user_id=messages.sender_id))
);

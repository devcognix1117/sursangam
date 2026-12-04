-- SurSangam community schema (members-only). Run once in the Supabase SQL editor.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null default 'Singer' check (char_length(name) between 1 and 40),
  avatar_url text,
  bio text check (char_length(bio) <= 200),
  visibility text not null default 'public' check (visibility in ('public','friends','private')),
  created_at timestamptz not null default now()
);

create table if not exists public.friendships (
  requester uuid not null references public.profiles(id) on delete cascade,
  addressee uuid not null references public.profiles(id) on delete cascade,
  status text not null default 'pending' check (status in ('pending','accepted')),
  created_at timestamptz not null default now(),
  primary key (requester, addressee),
  check (requester <> addressee)
);

create table if not exists public.posts (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  title text not null check (char_length(title) between 1 and 120),
  video_path text not null,
  secs int,
  score int,
  audience text not null default 'everyone' check (audience in ('everyone','friends','selected','private')),
  comments_on boolean not null default true,
  created_at timestamptz not null default now()
);
create index if not exists posts_created_idx on public.posts (created_at desc);

create table if not exists public.post_viewers (
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null references public.profiles(id) on delete cascade,
  primary key (post_id, user_id)
);

create table if not exists public.likes (
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (post_id, user_id)
);

create table if not exists public.comments (
  id uuid primary key default gen_random_uuid(),
  post_id uuid not null references public.posts(id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  body text not null check (char_length(body) between 1 and 500),
  created_at timestamptz not null default now()
);

-- Helpers (security definer so policies don't recurse)
create or replace function public.is_friend(a uuid, b uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from friendships f where f.status = 'accepted'
    and ((f.requester = a and f.addressee = b) or (f.requester = b and f.addressee = a)));
$$;

create or replace function public.can_see_post(pid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from posts p where p.id = pid and auth.uid() is not null and (
    p.user_id = auth.uid()
    or p.audience = 'everyone'
    or (p.audience = 'friends' and is_friend(p.user_id, auth.uid()))
    or (p.audience = 'selected' and exists (select 1 from post_viewers v where v.post_id = p.id and v.user_id = auth.uid()))
  ));
$$;

create or replace function public.can_see_profile(pid uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select auth.uid() is not null and exists (select 1 from profiles p where p.id = pid and (
    p.id = auth.uid() or p.visibility = 'public'
    or (p.visibility = 'friends' and is_friend(p.id, auth.uid()))
    or exists (select 1 from friendships f where (f.requester = p.id and f.addressee = auth.uid()) or (f.addressee = p.id and f.requester = auth.uid()))
  ));
$$;

-- New user -> profile from Google/email metadata
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, name, avatar_url)
  values (new.id,
    left(coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'name', split_part(new.email, '@', 1), 'Singer'), 40),
    new.raw_user_meta_data->>'avatar_url')
  on conflict (id) do nothing;
  return new;
end; $$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();

-- Row level security: nothing is visible without signing in
alter table public.profiles enable row level security;
alter table public.friendships enable row level security;
alter table public.posts enable row level security;
alter table public.post_viewers enable row level security;
alter table public.likes enable row level security;
alter table public.comments enable row level security;

drop policy if exists p_sel on public.profiles;   create policy p_sel on public.profiles for select to authenticated using (can_see_profile(id));
drop policy if exists p_ins on public.profiles;   create policy p_ins on public.profiles for insert to authenticated with check (id = auth.uid());
drop policy if exists p_upd on public.profiles;   create policy p_upd on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists f_sel on public.friendships; create policy f_sel on public.friendships for select to authenticated using (auth.uid() in (requester, addressee));
drop policy if exists f_ins on public.friendships; create policy f_ins on public.friendships for insert to authenticated with check (requester = auth.uid() and status = 'pending');
drop policy if exists f_upd on public.friendships; create policy f_upd on public.friendships for update to authenticated using (addressee = auth.uid()) with check (addressee = auth.uid());
drop policy if exists f_del on public.friendships; create policy f_del on public.friendships for delete to authenticated using (auth.uid() in (requester, addressee));

drop policy if exists po_sel on public.posts; create policy po_sel on public.posts for select to authenticated using (can_see_post(id));
drop policy if exists po_ins on public.posts; create policy po_ins on public.posts for insert to authenticated with check (user_id = auth.uid());
drop policy if exists po_upd on public.posts; create policy po_upd on public.posts for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
drop policy if exists po_del on public.posts; create policy po_del on public.posts for delete to authenticated using (user_id = auth.uid());

drop policy if exists pv_sel on public.post_viewers; create policy pv_sel on public.post_viewers for select to authenticated using (user_id = auth.uid() or exists (select 1 from posts p where p.id = post_id and p.user_id = auth.uid()));
drop policy if exists pv_ins on public.post_viewers; create policy pv_ins on public.post_viewers for insert to authenticated with check (exists (select 1 from posts p where p.id = post_id and p.user_id = auth.uid()));
drop policy if exists pv_del on public.post_viewers; create policy pv_del on public.post_viewers for delete to authenticated using (exists (select 1 from posts p where p.id = post_id and p.user_id = auth.uid()));

drop policy if exists l_sel on public.likes; create policy l_sel on public.likes for select to authenticated using (can_see_post(post_id));
drop policy if exists l_ins on public.likes; create policy l_ins on public.likes for insert to authenticated with check (user_id = auth.uid() and can_see_post(post_id));
drop policy if exists l_del on public.likes; create policy l_del on public.likes for delete to authenticated using (user_id = auth.uid());

drop policy if exists c_sel on public.comments; create policy c_sel on public.comments for select to authenticated using (can_see_post(post_id));
drop policy if exists c_ins on public.comments; create policy c_ins on public.comments for insert to authenticated with check (user_id = auth.uid() and can_see_post(post_id) and exists (select 1 from posts p where p.id = post_id and p.comments_on));
drop policy if exists c_del on public.comments; create policy c_del on public.comments for delete to authenticated using (user_id = auth.uid() or exists (select 1 from posts p where p.id = post_id and p.user_id = auth.uid()));

-- Private video storage: <user id>/<file>; readable only when the post is visible
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('videos', 'videos', false, 52428800, array['video/webm','video/mp4','image/jpeg'])
on conflict (id) do update set public = false, file_size_limit = 52428800;

drop policy if exists v_ins on storage.objects; create policy v_ins on storage.objects for insert to authenticated with check (bucket_id = 'videos' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists v_del on storage.objects; create policy v_del on storage.objects for delete to authenticated using (bucket_id = 'videos' and (storage.foldername(name))[1] = auth.uid()::text);
drop policy if exists v_sel on storage.objects; create policy v_sel on storage.objects for select to authenticated using (bucket_id = 'videos' and ((storage.foldername(name))[1] = auth.uid()::text or exists (select 1 from public.posts p where p.video_path = name and public.can_see_post(p.id))));

select 'SurSangam schema ready' as status;
-- Data API access (this project doesn't auto-grant). anon gets nothing: members only.
grant usage on schema public to authenticated, service_role;
grant select, insert, update, delete on public.profiles, public.friendships, public.posts, public.post_viewers, public.likes, public.comments to authenticated;
grant all on public.profiles, public.friendships, public.posts, public.post_viewers, public.likes, public.comments to service_role;
grant execute on function public.is_friend(uuid, uuid), public.can_see_post(uuid), public.can_see_profile(uuid) to authenticated, service_role;
revoke all on public.profiles, public.friendships, public.posts, public.post_viewers, public.likes, public.comments from anon;
select 'grants ok' as status;

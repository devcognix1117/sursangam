-- SurSangam v9: visitor log for the admin panel. "Live now" needs no SQL (Supabase Realtime presence).
-- Run once in Supabase → SQL Editor. Replace CHANGE_ME with your own admin key first.
create extension if not exists pgcrypto with schema extensions;

create table if not exists public.ss_visitors (
  vid        text primary key,
  user_id    uuid references auth.users on delete set null,
  name       text,
  device     text,
  first_seen timestamptz not null default now(),
  last_seen  timestamptz not null default now(),
  visits     int not null default 1
);
alter table public.ss_visitors enable row level security;   -- no policies: only the functions below can touch it

create table if not exists public.ss_config (k text primary key, v text not null);
alter table public.ss_config enable row level security;

insert into public.ss_config (k, v) values ('admin_key_hash', extensions.crypt('CHANGE_ME', extensions.gen_salt('bf')))
on conflict (k) do update set v = excluded.v;

create or replace function public.ss_log_visit(p_vid text, p_name text, p_device text)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  if p_vid is null or length(p_vid) > 64 then return; end if;
  insert into ss_visitors (vid, user_id, name, device)
  values (p_vid, auth.uid(), left(p_name, 40), left(p_device, 60))
  on conflict (vid) do update set
    user_id   = coalesce(auth.uid(), ss_visitors.user_id),
    name      = coalesce(nullif(left(p_name, 40), 'Guest'), ss_visitors.name),
    device    = left(p_device, 60),
    visits    = ss_visitors.visits + case when ss_visitors.last_seen < now() - interval '30 minutes' then 1 else 0 end,
    last_seen = now();
end $$;

create or replace function public.ss_admin_visits(p_key text, p_days int default 7)
returns table (name text, signed_in boolean, device text, first_seen timestamptz, last_seen timestamptz, visits int)
language plpgsql security definer set search_path = public, extensions as $$
begin
  if not exists (select 1 from ss_config c where c.k = 'admin_key_hash' and c.v = crypt(p_key, c.v)) then
    raise exception 'bad admin key';
  end if;
  return query
    select coalesce(p.name, s.name, 'Guest'), s.user_id is not null, s.device, s.first_seen, s.last_seen, s.visits
    from ss_visitors s left join profiles p on p.id = s.user_id
    where s.last_seen > now() - make_interval(days => least(greatest(p_days, 1), 90))
    order by s.last_seen desc limit 500;
end $$;

revoke all on function public.ss_log_visit(text, text, text) from public;
revoke all on function public.ss_admin_visits(text, int) from public;
grant execute on function public.ss_log_visit(text, text, text) to anon, authenticated;
grant execute on function public.ss_admin_visits(text, int) to anon, authenticated;

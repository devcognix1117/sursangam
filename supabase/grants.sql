-- Data API access (this project doesn't auto-grant). anon gets nothing: members only.
grant usage on schema public to authenticated, service_role;
grant select, insert, update, delete on public.profiles, public.friendships, public.posts, public.post_viewers, public.likes, public.comments to authenticated;
grant all on public.profiles, public.friendships, public.posts, public.post_viewers, public.likes, public.comments to service_role;
grant execute on function public.is_friend(uuid, uuid), public.can_see_post(uuid), public.can_see_profile(uuid) to authenticated, service_role;
revoke all on public.profiles, public.friendships, public.posts, public.post_viewers, public.likes, public.comments from anon;
select 'grants ok' as status;

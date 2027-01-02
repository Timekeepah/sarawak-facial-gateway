-- MAD migration 002: profile picture (private storage bucket + one profiles column).
-- Additive only. Existing profiles rows keep avatar_path = null.
-- Not applied to the live project until Aleef approves (docs/mad/CONTRACT.md section 9).
--
-- UNDO (reverse all later MAD migrations first):
--   drop policy if exists avatars_select_own on storage.objects;
--   drop policy if exists avatars_insert_own on storage.objects;
--   drop policy if exists avatars_update_own on storage.objects;
--   drop policy if exists avatars_delete_own on storage.objects;
--   -- Only for a newly created bucket, empty and delete the 'avatars' bucket through the Storage API or the dashboard.
--   -- Do NOT use "delete from storage.buckets": Supabase blocks it (protect_delete trigger).
--   revoke update (avatar_path), select (avatar_path) on public.profiles from authenticated;
--   alter table public.profiles drop constraint if exists profiles_avatar_path_own_folder;
--   alter table public.profiles drop column if exists avatar_path;

set local lock_timeout = '5s';

alter table public.profiles add column if not exists avatar_path text;

-- The only path a profile may point at is its own fixed object. This stops a user
-- pointing avatar_path at someone else's file or at a path outside the bucket.
alter table public.profiles drop constraint if exists profiles_avatar_path_own_folder;
alter table public.profiles
  add constraint profiles_avatar_path_own_folder
  check (avatar_path is null or avatar_path = id::text || '/avatar.jpg');

-- Column-level grants, same style as the existing full_name grant. RLS "own row" still applies.
grant select (avatar_path) on public.profiles to authenticated;
grant update (avatar_path) on public.profiles to authenticated;

-- Private bucket. 2 MB cap. JPEG only (the object name is fixed to avatar.jpg; the app
-- converts the chosen picture to JPEG before upload). These limits are enforced by the
-- Storage API, and the MIME type is the one the client declares.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 2097152, array['image/jpeg'])
on conflict (id) do nothing;

-- Never repurpose another bucket or rely on object RLS for public downloads.
do $$
begin
  if not exists (
    select 1 from storage.buckets
    where id = 'avatars' and name = 'avatars' and public is false
      and file_size_limit = 2097152 and allowed_mime_types = array['image/jpeg']
  ) then
    raise exception 'avatars_bucket_incompatible' using errcode = '22023';
  end if;
end $$;

-- Object name must be <auth.uid()>/avatar.jpg. One folder per user, own folder only.
drop policy if exists avatars_select_own on storage.objects;
create policy avatars_select_own on storage.objects for select to authenticated
  using (bucket_id = 'avatars' and name = (select auth.uid())::text || '/avatar.jpg');

drop policy if exists avatars_insert_own on storage.objects;
create policy avatars_insert_own on storage.objects for insert to authenticated
  with check (
    bucket_id = 'avatars'
    and name = (select auth.uid())::text || '/avatar.jpg'
  );

drop policy if exists avatars_update_own on storage.objects;
create policy avatars_update_own on storage.objects for update to authenticated
  using (bucket_id = 'avatars' and name = (select auth.uid())::text || '/avatar.jpg')
  with check (bucket_id = 'avatars' and name = (select auth.uid())::text || '/avatar.jpg');

drop policy if exists avatars_delete_own on storage.objects;
create policy avatars_delete_own on storage.objects for delete to authenticated
  using (bucket_id = 'avatars' and name = (select auth.uid())::text || '/avatar.jpg');

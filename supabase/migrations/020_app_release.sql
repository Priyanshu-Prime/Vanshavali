-- Force update: one row the app reads at startup. If the app's build number
-- (the +N in pubspec's version) is below min_build, it shows a blocking
-- "Update required" screen whose button opens update_url.
-- Owner raises min_build by SQL / dashboard after a release is out:
--   update public.app_release set min_build = 22;
create table if not exists public.app_release (
  id boolean primary key default true check (id),  -- single row
  min_build integer not null default 0,
  update_url text not null
);

alter table public.app_release enable row level security;

drop policy if exists "app_release readable by everyone" on public.app_release;
create policy "app_release readable by everyone"
  on public.app_release for select
  to anon, authenticated
  using (true);
-- No insert/update/delete policies: only the owner (service role / SQL) edits it.

-- arm64 APK: its Android versionCode (2000+N) is above both older arm64 and
-- universal installs, so it always installs as an upgrade.
insert into public.app_release (min_build, update_url)
values (0, 'https://github.com/Priyanshu-Prime/Vanshavali/releases/latest/download/app-arm64-v8a-release.apk')
on conflict (id) do nothing;

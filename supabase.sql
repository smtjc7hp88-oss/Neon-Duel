-- After running this script, set Auth > URL Configuration:
-- Site URL: https://smtjc7hp88-oss.github.io/Neon-Duel/
-- Additional redirect URL: https://smtjc7hp88-oss.github.io/Neon-Duel/**

create table if not exists public.player_profiles (
  user_id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null check (char_length(btrim(display_name)) between 1 and 12),
  profile jsonb not null check (jsonb_typeof(profile) = 'object'),
  best_score bigint not null default 0 check (best_score >= 0),
  best_level integer not null default 0 check (best_level between 0 and 30),
  wins bigint not null default 0 check (wins >= 0),
  updated_at timestamptz not null default now()
);

create unique index if not exists player_profiles_display_name_lower_key
  on public.player_profiles (lower(display_name));

alter table public.player_profiles enable row level security;

revoke all on public.player_profiles from public, anon, authenticated;
grant usage on schema public to anon, authenticated;
grant select, insert, update on public.player_profiles to authenticated;

drop policy if exists player_profiles_select_own on public.player_profiles;
create policy player_profiles_select_own
  on public.player_profiles for select to authenticated
  using ((select auth.uid()) = user_id);

drop policy if exists player_profiles_insert_own on public.player_profiles;
create policy player_profiles_insert_own
  on public.player_profiles for insert to authenticated
  with check ((select auth.uid()) = user_id);

drop policy if exists player_profiles_update_own on public.player_profiles;
create policy player_profiles_update_own
  on public.player_profiles for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);

create or replace function public.get_public_leaderboard(p_limit integer default 50)
returns table (
  display_name text,
  best_score bigint,
  best_level integer,
  wins bigint
)
language sql
stable
security definer
set search_path = ''
as $$
  select p.display_name, p.best_score, p.best_level, p.wins
  from public.player_profiles as p
  order by p.best_score desc, p.best_level desc, p.wins desc, p.display_name asc
  limit least(greatest(coalesce(p_limit, 50), 1), 100);
$$;

revoke all on function public.get_public_leaderboard(integer) from public, anon, authenticated;
grant execute on function public.get_public_leaderboard(integer) to anon, authenticated;

notify pgrst, 'reload schema';

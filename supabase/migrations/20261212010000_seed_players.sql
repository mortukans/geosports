-- Seed players: 13 named players so the tables are not empty while testing.
-- They are marked profiles.is_seed, show on every player's Friends table (as well as the World table) while
-- app_config 'show_seed' = 'true', and play every day through a pg_cron job. Before launch:
--   update app_config set value = 'false' where key = 'show_seed';   (hide)   or
--   delete from auth.users where id in (select id from profiles where is_seed);   (remove)

alter table public.profiles add column if not exists is_seed boolean not null default false;
insert into public.app_config (key, value) values ('show_seed', 'true') on conflict (key) do nothing;

-- the players
do $$
declare
  names text[] := array['pitchside_anna', 'lukas_k', 'GoalLineGeo', 'marta_runs', 'tifosi88', 'JK_Riga', 'netcord',
                        'offside_trap', 'sofia_m', 'bigsam_23', 'ruck_and_roll', 'pole_position', 'emils_v'];
  n text; uid uuid;
begin
  foreach n in array names loop
    if not exists (select 1 from public.profiles where username = n) then
      uid := gen_random_uuid();
      insert into auth.users (id, instance_id, aud, role, is_anonymous, created_at, updated_at, raw_app_meta_data, raw_user_meta_data)
      values (uid, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', true, now(), now(), '{}', '{}');
      update public.profiles set username = n, is_seed = true where id = uid;
    end if;
  end loop;
end $$;

-- one day of results for the seed players: most of them play, each with their own level and a little luck
create or replace function public.seed_players_play(p_day date)
returns int language plpgsql security definer set search_path = public as $$
declare r record; skill double precision; s int; scs int[]; played int := 0; i int;
begin
  for r in select id, username from profiles where is_seed loop
    -- a stable skill per player (0.35…0.85) and a stable ~80% chance to play on a given day
    skill := 0.35 + (abs(hashtext(r.username)) % 50) / 100.0;
    continue when (abs(hashtext(r.username || p_day::text)) % 100) >= 80;
    scs := '{}';
    for i in 1..5 loop
      s := greatest(0, least(1000, round(1000 * skill + ((abs(hashtext(r.username || p_day::text || i)) % 600) - 300))::int));
      scs := scs || s;
    end loop;
    insert into day_results (user_id, day, number, total, scores, on_time, finished_at)
    values (r.id, p_day, day_number(p_day), (select sum(x) from unnest(scs) x), scs, true,
            p_day + make_interval(hours => 7 + abs(hashtext(r.username)) % 14, mins => abs(hashtext(r.username || p_day::text)) % 60))
    on conflict (user_id, day) do nothing;
    if found then perform advance_run(r.id, p_day); played := played + 1; end if;
  end loop;
  return played;
end $$;
revoke execute on function public.seed_players_play(date) from public, anon, authenticated;

-- every Matchday so far
select public.seed_players_play(d::date)
from generate_series((select value::date from public.app_config where key = 'epoch'), current_date, interval '1 day') d;

-- and every day from now on, early in the morning UTC (before most of Europe plays)
create extension if not exists pg_cron;
select cron.schedule('seed-players-daily', '15 4 * * *', $$select public.seed_players_play(current_date)$$);

-- tables: seed players count as friends of everyone while show_seed is on
create or replace function public.leaderboard(p_scope text, p_period text, p_today date)
returns table (pos int, player uuid, name text, days int, points int, is_you boolean)
language sql stable security definer set search_path = public as $$
  with bounds as (
    select case p_period
             when 'today'  then p_today
             when 'week'   then date_trunc('week', p_today)::date
             else (select value::date from app_config where key = 'epoch') end as d0,
           p_today as d1
  ), pool as (
    select auth.uid() as id
    union select friend_id from friends where user_id = auth.uid() and p_scope = 'friends'
    union select id from profiles where is_seed and p_scope = 'friends'
          and (select value from app_config where key = 'show_seed') = 'true'
    union select user_id from day_results, bounds where p_scope = 'world' and on_time and day between d0 and d1
  ), totals as (
    select pool.id, count(r.day)::int as days, coalesce(sum(r.total), 0)::int as points
    from pool cross join bounds
    join profiles pr on pr.id = pool.id
    left join day_results r on r.user_id = pool.id and r.on_time and r.day between bounds.d0 and bounds.d1
    where not pr.is_seed or (select value from app_config where key = 'show_seed') = 'true'
    group by pool.id
  ), ranked as (
    select t.*, (rank() over (order by t.points desc))::int as pos from totals t
    where t.days > 0 or t.id = auth.uid()
  )
  select r.pos, r.id, coalesce(p.username, p.given_name, 'Guest'), r.days, r.points, r.id = auth.uid()
  from ranked r join profiles p on p.id = r.id
  where r.pos <= 100 or r.id = auth.uid()
  order by r.pos, r.points desc
  limit 101;
$$;

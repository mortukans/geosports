-- Numbers for the weekly owner report. Seed (test) players are always excluded. Service role only.
create or replace function public.weekly_stats(p_from date, p_to date) returns jsonb
language sql stable security definer set search_path = public as $$
with real_users as (select id, created_at from profiles where not is_seed),
g as (select g.* from guesses g join real_users u on u.id = g.user_id
      where (g.played_at at time zone 'Europe/Riga')::date between p_from and p_to),
dr as (select d.* from day_results d join real_users u on u.id = d.user_id
       where (d.finished_at at time zone 'Europe/Riga')::date between p_from and p_to),
daily as (select (played_at at time zone 'Europe/Riga')::date as day, count(distinct user_id) as players, count(*) as flags
          from g group by 1)
select jsonb_build_object(
  'players_total', (select count(*) from real_users),
  'players_new', (select count(*) from real_users where (created_at at time zone 'Europe/Riga')::date between p_from and p_to),
  'apple_accounts', (select count(*) from auth.users a join real_users u on u.id = a.id where not coalesce(a.is_anonymous, false)),
  'active_week', (select count(distinct user_id) from g),
  'flags', (select count(*) from g),
  'matchdays_finished', (select count(*) from dr),
  'avg_matchday', (select round(avg(total)) from dr),
  'best_matchday', (select max(total) from dr),
  'friend_links', (select count(*) from friends f join real_users u on u.id = f.user_id
                   where (f.created_at at time zone 'Europe/Riga')::date between p_from and p_to),
  'feedback', (select count(*) from feedback where (created_at at time zone 'Europe/Riga')::date between p_from and p_to),
  'returning', (select count(*) from (select user_id from g group by user_id having count(distinct (played_at at time zone 'Europe/Riga')::date) >= 2) x),
  'daily', coalesce((select jsonb_agg(jsonb_build_object('day', day, 'players', players, 'flags', flags) order by day) from daily), '[]'::jsonb)
) $$;
revoke all on function public.weekly_stats(date, date) from public, anon, authenticated;
grant execute on function public.weekly_stats(date, date) to service_role;

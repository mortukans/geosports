-- GeoSports backend v1.
-- Every install signs in anonymously (a guest) and can later sign in with Apple; a guest's results move to the
-- Apple account through a one-time merge code. The phone keeps playing offline against its own database and
-- sends each locked flag here; the SERVER recomputes the distance and score from the `places` table, so tables
-- can be trusted. Clients never read answers from here: places/days/round_sets have no client policies.

create extension if not exists pgcrypto with schema extensions;

-- ───────────────────────── content (seeded from content.json by tools/supabase/seed.mjs)

create table public.places (
  id          text primary key,
  sport       text not null,
  lat         double precision not null,
  lon         double precision not null,
  radius_km   double precision not null default 10
);

create table public.days (
  number      int primary key,                 -- 1-based position in the schedule cycle
  place_ids   text[] not null
);

create table public.round_sets (
  id          text primary key,                -- special or pack id
  kind        text not null check (kind in ('special', 'pack')),
  place_ids   text[] not null
);

create table public.app_config (
  key         text primary key,
  value       text not null
);
insert into public.app_config (key, value) values ('epoch', '2026-12-10');

alter table public.places     enable row level security;
alter table public.days       enable row level security;
alter table public.round_sets enable row level security;
alter table public.app_config enable row level security;

-- ───────────────────────── players

create table public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  username     text unique check (username ~ '^[A-Za-z0-9_]{3,16}$'),
  given_name   text check (char_length(given_name) <= 40),
  sports       text[] not null default '{}',
  friend_code  text not null unique default upper(substr(encode(extensions.gen_random_bytes(6), 'hex'), 1, 8)),
  created_at   timestamptz not null default now()
);

create table public.guesses (
  user_id     uuid not null references auth.users (id) on delete cascade,
  context     text not null check (context ~ '^(daily|archive|special|pack|random):[A-Za-z0-9_-]{1,64}$'),
  place_id    text not null references public.places (id),
  lat         double precision not null check (lat between -90 and 90),
  lon         double precision not null check (lon between -180 and 180),
  km          int not null,
  score       int not null,
  played_at   timestamptz not null default now(),
  primary key (user_id, context, place_id)
);

create table public.day_results (
  user_id      uuid not null references auth.users (id) on delete cascade,
  day          date not null,
  number       int not null,
  total        int not null,
  scores       int[] not null,
  on_time      boolean not null,
  finished_at  timestamptz not null default now(),
  primary key (user_id, day)
);
create index day_results_day on public.day_results (day) where on_time;

create table public.runs (
  user_id      uuid primary key references auth.users (id) on delete cascade,
  current      int not null default 0,
  best         int not null default 0,
  last_day     date,
  rain_delays  int not null default 0
);

create table public.stamps (
  user_id     uuid not null references auth.users (id) on delete cascade,
  special_id  text not null,
  total       int not null,
  earned_at   timestamptz not null default now(),
  primary key (user_id, special_id)
);

create table public.friends (
  user_id     uuid not null references auth.users (id) on delete cascade,
  friend_id   uuid not null references auth.users (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, friend_id),
  check (user_id <> friend_id)
);

create table public.merge_codes (
  code        text primary key,
  guest_id    uuid not null references auth.users (id) on delete cascade,
  created_at  timestamptz not null default now()
);

create table public.feedback (
  id           bigint generated always as identity primary key,
  ticket       text not null,
  user_id      uuid references auth.users (id) on delete set null,
  kind         text not null check (kind in ('bug', 'feature')),
  area         text,
  body         text not null check (char_length(body) between 1 and 4000),
  importance   int,
  screen       text,
  via          text,
  device       jsonb,
  wants_reply  boolean not null default false,
  image_paths  text[] not null default '{}',
  app_version  text,
  created_at   timestamptz not null default now(),
  status       text not null default 'new'
);

alter table public.profiles    enable row level security;
alter table public.guesses     enable row level security;
alter table public.day_results enable row level security;
alter table public.runs        enable row level security;
alter table public.stamps      enable row level security;
alter table public.friends     enable row level security;
alter table public.merge_codes enable row level security;
alter table public.feedback    enable row level security;

-- a player reads only their own rows; every write goes through the functions below
create policy "own profile"     on public.profiles    for select using (id = auth.uid());
create policy "own guesses"     on public.guesses     for select using (user_id = auth.uid());
create policy "own day results" on public.day_results for select using (user_id = auth.uid());
create policy "own run"         on public.runs        for select using (user_id = auth.uid());
create policy "own stamps"      on public.stamps      for select using (user_id = auth.uid());
create policy "own friends"     on public.friends     for select using (user_id = auth.uid());
create policy "send feedback"   on public.feedback    for insert with check (user_id = auth.uid());

-- ───────────────────────── helpers

create or replace function public.distance_km(lat1 double precision, lon1 double precision, lat2 double precision, lon2 double precision)
returns double precision language sql immutable as $$
  select 2 * 6371.0 * asin(least(1, sqrt(
    power(sin(radians(lat2 - lat1) / 2), 2) +
    cos(radians(lat1)) * cos(radians(lat2)) * power(sin(radians(lon2 - lon1) / 2), 2))));
$$;

create or replace function public.day_number(p_day date)
returns int language sql stable security definer set search_path = public as $$
  select (p_day - (select value::date from app_config where key = 'epoch')) + 1;
$$;

-- the five place ids of a Matchday (the schedule cycles)
create or replace function public.day_place_ids(p_day date)
returns text[] language sql stable security definer set search_path = public as $$
  select place_ids from days
  where number = ((day_number(p_day) - 1) % (select count(*) from days) + (select count(*) from days)) % (select count(*) from days) + 1;
$$;

-- profile row for every new auth user (guests included)
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id) values (new.id) on conflict do nothing;
  insert into runs (user_id) values (new.id) on conflict do nothing;
  return new;
end $$;
create trigger on_auth_user_created after insert on auth.users for each row execute function public.handle_new_user();

-- the run, same rules as RunState.finish on the phone (one rain delay per 7-day run, max one held)
create or replace function public.advance_run(p_user uuid, p_day date)
returns void language plpgsql security definer set search_path = public as $$
declare r runs; gap int;
begin
  insert into runs (user_id) values (p_user) on conflict do nothing;
  select * into r from runs where user_id = p_user for update;
  if r.last_day is not null then
    gap := p_day - r.last_day;
    if gap <= 0 then return; end if;
    if gap = 1 then r.current := r.current + 1;
    elsif gap = 2 and r.rain_delays > 0 then r.rain_delays := r.rain_delays - 1; r.current := r.current + 1;
    else r.current := 1; end if;
  else
    r.current := 1;
  end if;
  r.last_day := p_day;
  r.best := greatest(r.best, r.current);
  if r.current > 0 and r.current % 7 = 0 then r.rain_delays := least(1, r.rain_delays + 1); end if;
  update runs set current = r.current, best = r.best, last_day = r.last_day, rain_delays = r.rain_delays where user_id = p_user;
end $$;

-- ───────────────────────── the game

-- Records one locked flag. Idempotent (the phone may resend from its outbox). The server computes km and score.
-- p_day is the player's local calendar day for daily/archive contexts; a daily flag counts as on time only if
-- that day is today somewhere on Earth (UTC−12…UTC+14) when it arrives, and the phone played it on that day.
create or replace function public.submit_guess(p_context text, p_place_id text, p_lat double precision, p_lon double precision,
                                               p_played_at timestamptz default now())
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  uid uuid := auth.uid();
  pl places;
  v_kind text := split_part(p_context, ':', 1);
  ref text := substr(p_context, length(split_part(p_context, ':', 1)) + 2);
  d double precision; shown double precision; v_score int; v_km int;
  ids text[]; n int; tot int; scs int[]; on_time boolean; dday date;
begin
  if uid is null then raise exception 'not signed in' using errcode = '28000'; end if;
  select * into pl from places where id = p_place_id;
  if not found then raise exception 'unknown place %', p_place_id using errcode = 'P0002'; end if;

  -- the place must belong to the round it is played in
  if v_kind in ('daily', 'archive') then
    dday := ref::date;
    ids := day_place_ids(dday);
  elsif v_kind in ('special', 'pack') then
    select place_ids into ids from round_sets where id = ref;
  elsif v_kind = 'random' then
    ids := array[p_place_id];
  else
    raise exception 'bad context' using errcode = '22023';
  end if;
  if ids is null or not (p_place_id = any (ids)) then
    raise exception 'place % is not in %', p_place_id, p_context using errcode = '22023';
  end if;

  d := distance_km(p_lat, p_lon, pl.lat, pl.lon);
  shown := greatest(0, d - pl.radius_km);
  v_score := case when d <= pl.radius_km then 1000 else round(1000 * exp(-shown / 2000))::int end;
  v_km := round(shown)::int;

  insert into guesses (user_id, context, place_id, lat, lon, km, score, played_at)
  values (uid, p_context, p_place_id, p_lat, p_lon, v_km, v_score, least(coalesce(p_played_at, now()), now()))
  on conflict (user_id, context, place_id) do nothing;

  -- round complete → day result, run, stamp
  select count(*), coalesce(sum(g.score), 0) into n, tot from guesses g
  where g.user_id = uid and g.context = p_context and g.place_id = any (ids);
  if v_kind in ('daily', 'archive') and n >= array_length(ids, 1) then
    select array_agg(coalesce(g.score, 0) order by ord) into scs
    from unnest(ids) with ordinality as u(pid, ord)
    left join guesses g on g.user_id = uid and g.context = p_context and g.place_id = u.pid;
    on_time := v_kind = 'daily'
      and dday between (now() at time zone 'Etc/GMT+12')::date and (now() at time zone 'Etc/GMT-14')::date;
    insert into day_results (user_id, day, number, total, scores, on_time)
    values (uid, dday, day_number(dday), tot, scs, on_time)
    on conflict (user_id, day) do nothing;
    if on_time then perform advance_run(uid, dday); end if;
  elsif v_kind = 'special' and n >= array_length(ids, 1) then
    insert into stamps (user_id, special_id, total) values (uid, ref, tot) on conflict do nothing;
  end if;

  select g.km, g.score into v_km, v_score from guesses g where g.user_id = uid and g.context = p_context and g.place_id = p_place_id;
  return jsonb_build_object('km', v_km, 'score', v_score);
end $$;

-- ───────────────────────── profile

create or replace function public.update_profile(p_username text default null, p_given_name text default null, p_sports text[] default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); p profiles;
begin
  if uid is null then raise exception 'not signed in' using errcode = '28000'; end if;
  if p_username is not null then
    if p_username !~ '^[A-Za-z0-9_]{3,16}$' then raise exception 'bad username' using errcode = '22023'; end if;
    if exists (select 1 from profiles where lower(username) = lower(p_username) and id <> uid) then
      raise exception 'username taken' using errcode = '23505';
    end if;
  end if;
  update profiles set
    username   = coalesce(p_username, username),
    given_name = coalesce(nullif(trim(p_given_name), ''), given_name),
    sports     = coalesce(p_sports, sports)
  where id = uid returning * into p;
  return jsonb_build_object('username', p.username, 'given_name', p.given_name, 'friend_code', p.friend_code);
end $$;

create or replace function public.username_available(p_username text)
returns boolean language sql stable security definer set search_path = public as $$
  select p_username ~ '^[A-Za-z0-9_]{3,16}$'
     and not exists (select 1 from profiles where lower(username) = lower(p_username) and id <> auth.uid());
$$;

-- ───────────────────────── guest → Apple account

-- Step 1, signed in as the guest: get a one-time code (valid 15 minutes).
create or replace function public.create_merge_code()
returns text language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); c text;
begin
  if uid is null then raise exception 'not signed in' using errcode = '28000'; end if;
  delete from merge_codes where guest_id = uid or created_at < now() - interval '15 minutes';
  c := encode(extensions.gen_random_bytes(24), 'hex');
  insert into merge_codes (code, guest_id) values (c, uid);
  return c;
end $$;

-- Step 2, signed in with Apple: move the guest's results here and delete the guest. Rows the account already
-- has win (an account that played the same day keeps its own result). The longer run wins.
create or replace function public.merge_guest(p_code text)
returns jsonb language plpgsql security definer set search_path = public, auth as $$
declare uid uuid := auth.uid(); g uuid; gr runs; mr runs; moved int;
begin
  if uid is null then raise exception 'not signed in' using errcode = '28000'; end if;
  delete from merge_codes where code = p_code and created_at > now() - interval '15 minutes' returning guest_id into g;
  if g is null then raise exception 'merge code invalid or expired' using errcode = '22023'; end if;
  if g = uid then return jsonb_build_object('moved', 0); end if;

  insert into guesses (user_id, context, place_id, lat, lon, km, score, played_at)
    select uid, context, place_id, lat, lon, km, score, played_at from guesses where user_id = g
    on conflict do nothing;
  get diagnostics moved = row_count;
  insert into day_results (user_id, day, number, total, scores, on_time, finished_at)
    select uid, day, number, total, scores, on_time, finished_at from day_results where user_id = g
    on conflict do nothing;
  insert into stamps (user_id, special_id, total, earned_at)
    select uid, special_id, total, earned_at from stamps where user_id = g on conflict do nothing;
  insert into friends (user_id, friend_id) select uid, friend_id from friends where user_id = g and friend_id <> uid on conflict do nothing;
  insert into friends (user_id, friend_id) select user_id, uid from friends where friend_id = g and user_id <> uid on conflict do nothing;

  select * into gr from runs where user_id = g;
  select * into mr from runs where user_id = uid;
  if gr.user_id is not null and (mr.user_id is null or coalesce(gr.last_day, '1970-01-01') > coalesce(mr.last_day, '1970-01-01')) then
    insert into runs (user_id, current, best, last_day, rain_delays) values (uid, gr.current, greatest(gr.best, coalesce(mr.best, 0)), gr.last_day, gr.rain_delays)
    on conflict (user_id) do update set current = excluded.current, best = excluded.best, last_day = excluded.last_day, rain_delays = excluded.rain_delays;
  end if;
  update profiles p set sports = case when cardinality(p.sports) = 0 then gp.sports else p.sports end
    from profiles gp where p.id = uid and gp.id = g;
  update feedback set user_id = uid where user_id = g;

  delete from auth.users where id = g;   -- cascades the guest's rows
  return jsonb_build_object('moved', moved);
end $$;

-- ───────────────────────── account

-- Everything the phone needs to rebuild its database after signing in on a new device.
create or replace function public.my_state()
returns jsonb language sql stable security definer set search_path = public as $$
  select jsonb_build_object(
    'profile', (select to_jsonb(p) - 'id' from profiles p where id = auth.uid()),
    'run',     (select to_jsonb(r) - 'user_id' from runs r where user_id = auth.uid()),
    'guesses', coalesce((select jsonb_agg(to_jsonb(g) - 'user_id') from guesses g where user_id = auth.uid()), '[]'),
    'days',    coalesce((select jsonb_agg(to_jsonb(d) - 'user_id') from day_results d where user_id = auth.uid()), '[]'),
    'stamps',  coalesce((select jsonb_agg(to_jsonb(s) - 'user_id') from stamps s where user_id = auth.uid()), '[]'));
$$;

create or replace function public.delete_me()
returns void language plpgsql security definer set search_path = public, auth as $$
begin
  if auth.uid() is null then raise exception 'not signed in' using errcode = '28000'; end if;
  update feedback set user_id = null where user_id = auth.uid();
  delete from auth.users where id = auth.uid();
end $$;

-- ───────────────────────── friends

create or replace function public.add_friend(p_code text)
returns jsonb language plpgsql security definer set search_path = public as $$
declare uid uuid := auth.uid(); f profiles;
begin
  if uid is null then raise exception 'not signed in' using errcode = '28000'; end if;
  select * into f from profiles where friend_code = upper(trim(p_code));
  if not found then raise exception 'no player with that code' using errcode = 'P0002'; end if;
  if f.id = uid then raise exception 'that is your own code' using errcode = '22023'; end if;
  insert into friends (user_id, friend_id) values (uid, f.id), (f.id, uid) on conflict do nothing;
  return jsonb_build_object('name', coalesce(f.username, f.given_name, 'Player'));
end $$;

create or replace function public.remove_friend(p_friend uuid)
returns void language sql security definer set search_path = public as $$
  delete from friends where (user_id = auth.uid() and friend_id = p_friend) or (user_id = p_friend and friend_id = auth.uid());
$$;

-- ───────────────────────── tables
-- p_scope 'friends' (you + friends) or 'world' (top 100 + your row); p_period 'today' | 'week' | 'season'.
-- Only on-time daily results count. Names: username, else first name, else 'Guest'.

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
    union select user_id from day_results, bounds where p_scope = 'world' and on_time and day between d0 and d1
  ), totals as (
    select pool.id, count(r.day)::int as days, coalesce(sum(r.total), 0)::int as points
    from pool cross join bounds
    left join day_results r on r.user_id = pool.id and r.on_time and r.day between bounds.d0 and bounds.d1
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

-- ───────────────────────── permissions: clients call the functions, nothing else

revoke all on all tables in schema public from anon, authenticated;
grant select on public.profiles, public.guesses, public.day_results, public.runs, public.stamps, public.friends to authenticated;
grant insert on public.feedback to authenticated;
revoke execute on all functions in schema public from public, anon;
grant execute on function public.submit_guess(text, text, double precision, double precision, timestamptz),
                         public.update_profile(text, text, text[]),
                         public.username_available(text),
                         public.create_merge_code(),
                         public.merge_guest(text),
                         public.my_state(),
                         public.delete_me(),
                         public.add_friend(text),
                         public.remove_friend(uuid),
                         public.leaderboard(text, text, date)
  to authenticated;

-- ───────────────────────── feedback screenshots: private bucket, each player writes only into their own folder

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('feedback', 'feedback', false, 5242880, array['image/jpeg', 'image/png'])
on conflict (id) do nothing;

create policy "feedback upload own folder" on storage.objects for insert to authenticated
  with check (bucket_id = 'feedback' and (storage.foldername(name))[1] = auth.uid()::text);

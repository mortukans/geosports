-- Harmless public endpoint for the daily keep-awake job (free projects pause after ~7 idle days).
create or replace function public.ping() returns boolean language sql stable as $$ select true $$;
revoke all on function public.ping() from public;
grant execute on function public.ping() to anon, authenticated;

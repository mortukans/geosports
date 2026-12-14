-- Sign in with Apple refresh tokens, kept server-side only so the account function can revoke them when a
-- player deletes their account (App Store Review Guideline 5.1.1(v)). No client policies: only the service role.
create table if not exists public.apple_tokens (
  user_id        uuid primary key references auth.users (id) on delete cascade,
  refresh_token  text not null,
  updated_at     timestamptz not null default now()
);
alter table public.apple_tokens enable row level security;
revoke all on public.apple_tokens from anon, authenticated;

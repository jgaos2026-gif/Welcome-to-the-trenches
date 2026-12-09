-- 001_init.sql -- Welcome to the Trenches v1.1 backend schema.
-- Deploy: Supabase dashboard SQL editor, or `supabase db push`.
-- DEPLOYED-BUT-NOT-EXECUTED on this VM: there is no Postgres here, so
-- this file has only been sanity-checked for balanced syntax (see README).
-- The live check needs John's Supabase project.
--
-- Design law (SB688 spine / SB689 verification): "No unverified state
-- becomes trusted state." The leaderboard is server-computed from verified
-- ledger events only; clients never write it. The audit_log is append-only
-- and hash-chained, the same ledger pattern as scripts/ledger.gd.
--
-- CHAIN-CHECK NOTE (read this before assuming the SQL verifies hashes):
-- Postgres jsonb does NOT reproduce Godot's canonical JSON (sorted keys,
-- compact separators, integral floats without ".0"), so a PL/pgSQL function
-- cannot byte-reproduce the client's entry_id / entry_hash. THEREFORE:
--   * verify_save_chain() below does the STRUCTURAL check (seq order,
--     prev_hash linkage, well-formed 64-hex hashes, ledger_head match).
--   * The CRYPTOGRAPHIC recompute (canonical JSON + sha256 of every entry)
--     runs in the Edge Function (Deno WebCrypto, functions/_shared.ts),
--     which implements the identical canonicaliser as TrenchesLedger.
-- The SQL function is a defense-in-depth wrapper, not the proof.

create extension if not exists pgcrypto;

-- ---------------------------------------------------------------- profiles
create table if not exists public.profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  display_name text not null default 'Player',
  quarantined boolean not null default false,
  created_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
create policy "read own profile" on public.profiles
  for select using (auth.uid() = id);
create policy "update own profile" on public.profiles
  for update using (auth.uid() = id);
create policy "insert own profile" on public.profiles
  for insert with check (auth.uid() = id);
-- Phoenix pattern: quarantine, investigate, never delete. Only the service
-- role (edge functions) may set quarantined = true.
create policy "service role manages quarantine" on public.profiles
  for update using (auth.role() = 'service_role');

-- ---------------------------------------------------------------- saves
create table if not exists public.saves (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null references public.profiles (id) on delete cascade,
  save_blob jsonb not null,
  ledger_head text not null,
  chain_ok boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists saves_owner_idx on public.saves (owner, updated_at desc);
alter table public.saves enable row level security;
create policy "owner reads own saves" on public.saves
  for select using (auth.uid() = owner);
create policy "owner writes own saves" on public.saves
  for insert with check (auth.uid() = owner);
create policy "owner updates own saves" on public.saves
  for update using (auth.uid() = owner);

-- ---------------------------------------------------------------- leaderboard (server-computed, verified only)
create table if not exists public.leaderboard (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null references public.profiles (id) on delete cascade,
  rank_score int not null default 0,
  source_events jsonb not null default '[]'::jsonb,
  verified boolean not null default false,
  created_at timestamptz not null default now(),
  unique (owner)
);
create index if not exists leaderboard_score_idx on public.leaderboard (rank_score desc);
alter table public.leaderboard enable row level security;
-- Public read of verified rows only; NO client writes at all. The edge
-- function recomputes with the service role.
create policy "public reads verified leaderboard" on public.leaderboard
  for select using (verified = true);

-- ---------------------------------------------------------------- sessions (multiplayer)
create table if not exists public.sessions (
  id uuid primary key default gen_random_uuid(),
  host uuid not null references public.profiles (id) on delete cascade,
  mode text not null default 'co-op',
  players jsonb not null default '[]'::jsonb,
  state text not null default 'open'
    check (state in ('open', 'in_progress', 'closed')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists sessions_mode_state_idx on public.sessions (mode, state);
alter table public.sessions enable row level security;
-- A player reads only sessions they are in (their uuid is in players) or host.
create policy "read sessions you are in" on public.sessions
  for select using (
    auth.uid() = host
    or players @> to_jsonb(auth.uid()::text)
  );
create policy "host creates sessions" on public.sessions
  for insert with check (auth.uid() = host);
create policy "host updates sessions" on public.sessions
  for update using (auth.uid() = host);

-- ---------------------------------------------------------------- feed_posts (shared Block feed)
create table if not exists public.feed_posts (
  id uuid primary key default gen_random_uuid(),
  author uuid not null references public.profiles (id) on delete cascade,
  body text not null check (char_length(body) <= 280),
  kind text not null default 'post',
  likes int not null default 0,
  moderated boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists feed_posts_created_idx on public.feed_posts (created_at desc);
alter table public.feed_posts enable row level security;
-- Public read of MODERATED posts only; a post starts unmoderated and is
-- only visible after moderation.
create policy "public reads moderated posts" on public.feed_posts
  for select using (moderated = true);
create policy "author reads own posts" on public.feed_posts
  for select using (auth.uid() = author);
create policy "author writes own posts" on public.feed_posts
  for insert with check (auth.uid() = author);

-- Rate limit (DB check, enforced alongside the edge function):
-- max 5 posts/hour per author. The trigger below refuses the 6th.
create or replace function public.feed_posts_last_hour(p_author uuid)
returns int language sql stable as $$
  select count(*)::int from public.feed_posts
  where author = p_author and created_at > now() - interval '1 hour';
$$;

create or replace function public.enforce_feed_rate_limit()
returns trigger language plpgsql as $$
begin
  if public.feed_posts_last_hour(new.author) >= 5 then
    raise exception 'feed rate limit: max 5 posts per hour';
  end if;
  return new;
end;
$$;
drop trigger if exists feed_rate_limit_trigger on public.feed_posts;
create trigger feed_rate_limit_trigger
  before insert on public.feed_posts
  for each row execute function public.enforce_feed_rate_limit();

-- ---------------------------------------------------------------- live_events (keyed to real dates)
create table if not exists public.live_events (
  id uuid primary key default gen_random_uuid(),
  event_key text not null unique,
  title text not null,
  starts_at timestamptz not null,
  ends_at timestamptz not null,
  payload jsonb not null default '{}'::jsonb,
  check (ends_at > starts_at)
);
alter table public.live_events enable row level security;
create policy "public reads live events" on public.live_events
  for select using (true);

-- Seed the real-date events (July 4th fireworks, Christmas). The edge
-- function filters by the real date/time; nothing here is game-clock time.
insert into public.live_events (event_key, title, starts_at, ends_at, payload)
values
  ('fireworks-july4', 'July 4th Fireworks on 26th',
   (date_trunc('year', now()) + interval '6 months 3 days')::timestamptz,
   (date_trunc('year', now()) + interval '6 months 3 days 23 hours 59 minutes')::timestamptz,
   '{"reward_cash": 250, "reward": "fireworks_show"}'::jsonb),
  ('christmas-block', 'Christmas on the Block',
   (date_trunc('year', now()) + interval '11 months 24 days')::timestamptz,
   (date_trunc('year', now()) + interval '11 months 24 days 23 hours 59 minutes')::timestamptz,
   '{"reward_cash": 500, "reward": "christmas_bonus"}'::jsonb)
on conflict (event_key) do nothing;

-- ---------------------------------------------------------------- audit_log (append-only, hash-chained)
create table if not exists public.audit_log (
  id uuid primary key default gen_random_uuid(),
  actor uuid references public.profiles (id) on delete set null,
  action text not null,
  payload jsonb not null default '{}'::jsonb,
  prev_hash text not null,
  hash text not null,
  created_at timestamptz not null default now()
);
create index if not exists audit_log_actor_idx on public.audit_log (actor, created_at desc);
alter table public.audit_log enable row level security;
-- Insert via service role only (edge functions). Read own rows only.
create policy "service role writes audit" on public.audit_log
  for insert with check (auth.role() = 'service_role');
create policy "read own audit rows" on public.audit_log
  for select using (auth.uid() = actor);
-- No UPDATE / DELETE policy on purpose: append-only. Any UPDATE/DELETE
-- attempt by a client is denied by RLS.

-- Hash helper: sha256(prev_hash || canonical-ish payload text) via pgcrypto.
-- NOTE: payload::text is Postgres jsonb text, NOT Godot canonical JSON, so
-- this helper is for the SQL-side chain only. The authoritative audit hash
-- is computed by the edge function (Deno WebCrypto + canonical JSON, and
-- signed with Ed25519 server-side) and inserted explicitly.
create or replace function public.audit_hash(p_prev text, p_payload jsonb)
returns text language sql immutable as $$
  select encode(digest(p_prev || p_payload::text, 'sha256'), 'hex');
$$;

-- ---------------------------------------------------------------- verify_save_chain (STRUCTURAL)
-- Returns false on: non-array/empty ledger, seq out of order, prev_hash
-- break, malformed (non-64-hex) entry hashes, ledger_head mismatch.
-- It does NOT recompute entry hashes (see the note at the top of this file:
-- Postgres cannot reproduce Godot canonical JSON). The edge function does
-- the cryptographic recompute before this function is ever trusted.
create or replace function public.verify_save_chain(p_save jsonb)
returns boolean language plpgsql stable as $$
declare
  v_ledger jsonb;
  v_n int;
  v_i int;
  v_entry jsonb;
  v_expected_prev text := 'GENESIS';
  v_head text;
begin
  v_ledger := p_save -> 'ledger';
  if v_ledger is null or jsonb_typeof(v_ledger) <> 'array' then
    return false;
  end if;
  v_n := jsonb_array_length(v_ledger);
  if v_n = 0 then
    return false;
  end if;
  for v_i in 0 .. v_n - 1 loop
    v_entry := v_ledger -> v_i;
    if (v_entry ->> 'seq')::int <> v_i then
      return false;
    end if;
    if (v_entry ->> 'prev_hash') <> v_expected_prev then
      return false;
    end if;
    if (v_entry ->> 'entry_id') !~ '^[0-9a-f]{64}$'
       or (v_entry ->> 'entry_hash') !~ '^[0-9a-f]{64}$' then
      return false;
    end if;
    v_expected_prev := v_entry ->> 'entry_hash';
  end loop;
  v_head := p_save ->> 'ledger_head';
  if v_head is not null and v_head <> v_expected_prev then
    return false;
  end if;
  return true;
end;
$$;

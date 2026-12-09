-- Warcrest website: run this once in Supabase (SQL Editor > New query > paste > Run).
-- Everything is read and written by the website's server (with the service key),
-- which checks who's signed in and their role first. Row level security is on with
-- no open policies, so nothing can be read with the public key directly.

create extension if not exists pgcrypto;

-- A signed-in person (Discord account).
create table if not exists profiles (
  id uuid primary key references auth.users (id) on delete cascade,
  discord_id text,
  name text not null default '',
  avatar_url text,
  created_at timestamptz not null default now()
);

-- A guild on the site.
create table if not exists guilds (
  id uuid primary key default gen_random_uuid(),
  slug text not null unique,
  name text not null,                -- must match the in-game guild name for uploads
  realm text not null default '',
  owner uuid not null references profiles (id),
  join_code text not null unique default encode(gen_random_bytes(6), 'hex'),
  upload_token_hash text,            -- sha256 of the companion app's upload key
  discord_server_id text unique,     -- the Discord server the bot is linked to
  discord_channel_id text,           -- where the bot posts raids and recaps
  latest_upload_id bigint,
  public boolean not null default false,  -- a public page for recruiting
  created_at timestamptz not null default now()
);

-- Who can see a guild, and what they can do.
create table if not exists guild_members (
  guild_id uuid not null references guilds (id) on delete cascade,
  user_id uuid not null references profiles (id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'officer', 'member')),
  character text not null default '',   -- their main, as in game
  joined_at timestamptz not null default now(),
  primary key (guild_id, user_id)
);

-- Each export uploaded (pasted code or companion app). The newest is shown.
create table if not exists uploads (
  id bigserial primary key,
  guild_id uuid not null references guilds (id) on delete cascade,
  user_id uuid references profiles (id) on delete set null,
  character text not null default '',
  source text not null check (source in ('code', 'app')),
  addon_version text not null default '',
  exported_at timestamptz not null,
  data jsonb not null,
  created_at timestamptz not null default now()
);
create index if not exists uploads_guild on uploads (guild_id, created_at desc);

-- Sign-ups made on the website or in Discord (in-game sign-ups come with uploads).
create table if not exists web_signups (
  id bigserial primary key,
  guild_id uuid not null references guilds (id) on delete cascade,
  raid_id text not null,             -- the raid's id from the add-on
  user_id uuid references profiles (id) on delete set null,
  character text not null,
  status text not null check (status in ('accept', 'tentative', 'decline')),
  role text not null check (role in ('tank', 'healer', 'dps')),
  note text not null default '',
  source text not null default 'web' check (source in ('web', 'discord')),
  updated_at timestamptz not null default now(),
  unique (guild_id, raid_id, character)
);

-- Soft reserves: up to two items per raid per character.
create table if not exists soft_reserves (
  id bigserial primary key,
  guild_id uuid not null references guilds (id) on delete cascade,
  raid_id text not null,
  user_id uuid references profiles (id) on delete set null,
  character text not null,
  item text not null,
  created_at timestamptz not null default now(),
  unique (guild_id, raid_id, character, item)
);

-- Absences: "away from the 12th to the 20th".
create table if not exists absences (
  id bigserial primary key,
  guild_id uuid not null references guilds (id) on delete cascade,
  user_id uuid references profiles (id) on delete set null,
  character text not null,
  from_date date not null,
  to_date date not null,
  note text not null default '',
  created_at timestamptz not null default now(),
  check (to_date >= from_date)
);

alter table profiles enable row level security;
alter table guilds enable row level security;
alter table guild_members enable row level security;
alter table uploads enable row level security;
alter table web_signups enable row level security;
alter table soft_reserves enable row level security;
alter table absences enable row level security;

-- New Discord sign-ins get a profile.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles (id, discord_id, name, avatar_url)
  values (new.id,
          new.raw_user_meta_data ->> 'provider_id',
          coalesce(new.raw_user_meta_data ->> 'full_name', new.raw_user_meta_data ->> 'name', ''),
          new.raw_user_meta_data ->> 'avatar_url')
  on conflict (id) do nothing;
  return new;
end $$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
  for each row execute function public.handle_new_user();

-- Keep only the 50 newest uploads per guild.
create or replace function public.trim_uploads() returns trigger
language plpgsql as $$
begin
  delete from uploads where guild_id = new.guild_id and id not in (
    select id from uploads where guild_id = new.guild_id order by created_at desc limit 50);
  return null;
end $$;

drop trigger if exists uploads_trim on uploads;
create trigger uploads_trim after insert on uploads
  for each row execute function public.trim_uploads();

-- Raids the Discord bot has already posted (so each is posted once).
create table if not exists bot_posts (
  guild_id uuid not null references guilds (id) on delete cascade,
  raid_id text not null,
  message_id text not null,
  posted_at timestamptz not null default now(),
  primary key (guild_id, raid_id)
);
alter table bot_posts enable row level security;

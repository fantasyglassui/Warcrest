-- Warcrest website, update 2: Battle.net linking, characters, Blizzard rosters, join requests.
-- Run once in Supabase (SQL Editor > New query > paste > Run). Safe to run again.

-- A person's Battle.net account, once they link it.
alter table profiles add column if not exists bnet_id bigint unique;
alter table profiles add column if not exists bnet_battletag text;
alter table profiles add column if not exists bnet_linked_at timestamptz;

-- Where a guild is on Blizzard's armory, and whether linked players join on their own.
alter table guilds add column if not exists region text not null default 'us' check (region in ('us', 'eu'));
alter table guilds add column if not exists blizzard_slug text;            -- blank: made from the name
alter table guilds add column if not exists auto_join boolean not null default true;
alter table guilds add column if not exists roster_synced_at timestamptz;

-- Characters the site knows: from a linked Battle.net account (verified), a guild
-- roster from Blizzard, or typed by a player (unverified until an officer approves).
create table if not exists characters (
  id bigserial primary key,
  region text not null default 'us',
  slug text not null,                     -- first-surname in lower case, as Blizzard's armory has it
  name text not null,                     -- as shown, "First Surname"
  blizzard_id bigint,
  user_id uuid references profiles (id) on delete set null,
  verified boolean not null default false,
  level int not null default 0,
  class text not null default '',
  race text not null default '',
  guild_name text not null default '',
  guild_rank int,
  item_level int,
  updated_at timestamptz not null default now(),
  unique (region, slug)
);
create index if not exists characters_user on characters (user_id);
create index if not exists characters_guild on characters (region, lower(guild_name));

-- The guild roster as Blizzard last gave it.
create table if not exists blizzard_rosters (
  guild_id uuid primary key references guilds (id) on delete cascade,
  members jsonb not null,
  fetched_at timestamptz not null default now()
);

-- Cached character pages (profile and gear), refreshed every few hours.
create table if not exists character_profiles (
  region text not null,
  slug text not null,
  summary jsonb,
  equipment jsonb,
  fetched_at timestamptz not null default now(),
  primary key (region, slug)
);

-- "That's my character" claims an officer has to approve.
create table if not exists join_requests (
  id bigserial primary key,
  guild_id uuid not null references guilds (id) on delete cascade,
  user_id uuid not null references profiles (id) on delete cascade,
  character text not null,
  status text not null default 'pending' check (status in ('pending', 'approved', 'declined')),
  created_at timestamptz not null default now(),
  unique (guild_id, user_id)
);

alter table characters enable row level security;
alter table blizzard_rosters enable row level security;
alter table character_profiles enable row level security;
alter table join_requests enable row level security;

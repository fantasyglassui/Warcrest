-- Warcrest website, update 5: soft reserve rules, loot history, loot council, BiS lists, gear planner.
-- Run once in Supabase. Safe to run again.

alter table guilds add column if not exists sr_per_raid int not null default 2 check (sr_per_raid between 0 and 5);
alter table guilds add column if not exists sr_weights boolean not null default true; -- +1 for each week in a row on the same item

-- Who got what.
create table if not exists loot_history (
  id bigserial primary key,
  guild_id uuid not null references guilds (id) on delete cascade,
  raid_id uuid references site_raids (id) on delete set null,
  character text not null,
  item text not null,
  item_id int,
  boss text not null default '',
  response text not null default '',        -- Need / BiS / Off spec / Council ...
  note text not null default '',
  source text not null default 'site' check (source in ('site', 'rclc', 'council')),
  awarded_at timestamptz not null default now(),
  created_by uuid references profiles (id) on delete set null,
  unique (guild_id, character, item, awarded_at)
);
create index if not exists loot_history_guild on loot_history (guild_id, awarded_at desc);

-- Loot council: officers vote on who gets an item.
create table if not exists loot_councils (
  id uuid primary key default gen_random_uuid(),
  guild_id uuid not null references guilds (id) on delete cascade,
  raid_id uuid references site_raids (id) on delete set null,
  item text not null,
  item_id int,
  candidates jsonb not null default '[]',
  status text not null default 'open' check (status in ('open', 'closed')),
  winner text,
  created_by uuid references profiles (id) on delete set null,
  created_at timestamptz not null default now()
);
create table if not exists loot_votes (
  council_id uuid not null references loot_councils (id) on delete cascade,
  user_id uuid not null references profiles (id) on delete cascade,
  candidate text not null,
  primary key (council_id, user_id)
);

-- BiS lists: per character, spec and phase, an item per slot.
create table if not exists bis_lists (
  id uuid primary key default gen_random_uuid(),
  guild_id uuid not null references guilds (id) on delete cascade,
  user_id uuid references profiles (id) on delete set null,
  character text not null,
  spec text not null,
  phase int not null default 1,
  items jsonb not null default '{}',          -- {"Head": {"name": "...", "id": 16921}}
  updated_at timestamptz not null default now(),
  unique (guild_id, character, spec, phase)
);

-- Gear planner: stat weights per spec, and candidate items per slot.
create table if not exists gear_plans (
  id uuid primary key default gen_random_uuid(),
  guild_id uuid not null references guilds (id) on delete cascade,
  user_id uuid references profiles (id) on delete set null,
  character text not null,
  spec text not null,
  weights jsonb not null default '{}',        -- {"STRENGTH": 2, "AGILITY": 1}
  candidates jsonb not null default '{}',     -- {"Head": [16921, 16866]}
  updated_at timestamptz not null default now(),
  unique (guild_id, character, spec)
);

-- Item data from Blizzard (name, quality, stats), kept so pages don't ask twice.
create table if not exists items_cache (
  item_id int primary key,
  data jsonb not null,
  fetched_at timestamptz not null default now()
);

alter table loot_history enable row level security;
alter table loot_councils enable row level security;
alter table loot_votes enable row level security;
alter table bis_lists enable row level security;
alter table gear_plans enable row level security;
alter table items_cache enable row level security;

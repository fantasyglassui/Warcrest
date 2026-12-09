-- Warcrest website, update 4: raid groups, comp templates, boss assignments. Run once. Safe to run again.

-- Who goes in which party: {"groups": [["Ann","Bob",...], ...], "bench": [...]}.
create table if not exists raid_groups (
  raid_id uuid primary key references site_raids (id) on delete cascade,
  layout jsonb not null default '{"groups": [], "bench": []}',
  updated_at timestamptz not null default now()
);

-- "Our 40-man": how many of each role (and class) a raid wants.
create table if not exists comp_templates (
  id uuid primary key default gen_random_uuid(),
  guild_id uuid not null references guilds (id) on delete cascade,
  name text not null,
  size int not null default 40,
  targets jsonb not null default '{"tank": 4, "healer": 10, "melee": 13, "ranged": 13}',
  classes jsonb not null default '{}',     -- {"PRIEST": 5, "DRUID": 3}: at least this many
  created_by uuid references profiles (id) on delete set null,
  created_at timestamptz not null default now()
);
alter table site_raids add column if not exists template_id uuid references comp_templates (id) on delete set null;

-- Boss assignment sheets: rows of "job: players", a map and notes. Templates have no raid.
create table if not exists boss_plans (
  id uuid primary key default gen_random_uuid(),
  guild_id uuid not null references guilds (id) on delete cascade,
  raid_id uuid references site_raids (id) on delete cascade,
  boss text not null,
  name text not null default '',            -- template name
  is_template boolean not null default false,
  map_url text not null default '',
  rows jsonb not null default '[]',          -- [{"label": "Main tank", "players": ["Bob"]}]
  notes text not null default '',
  position int not null default 0,
  updated_at timestamptz not null default now()
);
create index if not exists boss_plans_raid on boss_plans (raid_id, position);
create index if not exists boss_plans_guild on boss_plans (guild_id, is_template);

-- Officers' priority list for auto split, per guild.
alter table guilds add column if not exists split_priority text not null default '';

-- Soft reserves for raids planned on the site (two per character per raid by default).
create table if not exists site_reserves (
  id bigserial primary key,
  raid_id uuid not null references site_raids (id) on delete cascade,
  guild_id uuid not null references guilds (id) on delete cascade,
  user_id uuid references profiles (id) on delete set null,
  character text not null,
  item text not null,
  item_id int,
  created_at timestamptz not null default now(),
  unique (raid_id, character, item)
);
create index if not exists site_reserves_raid on site_reserves (raid_id);

alter table raid_groups enable row level security;
alter table site_reserves enable row level security;
alter table comp_templates enable row level security;
alter table boss_plans enable row level security;

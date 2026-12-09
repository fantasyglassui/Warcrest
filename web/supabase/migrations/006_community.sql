-- Warcrest website, update 6: guild bank, recruiting (guild finder, applications), PUG raids.
-- Run once in Supabase. Safe to run again.

-- Guild bank requests: an item, gold, or a gold loan to pay back.
create table if not exists bank_requests (
  id bigserial primary key,
  guild_id uuid not null references guilds (id) on delete cascade,
  user_id uuid references profiles (id) on delete set null,
  character text not null,
  kind text not null check (kind in ('item', 'gold', 'loan')),
  item text not null default '',
  qty int not null default 1,
  gold int not null default 0,                 -- whole gold
  repaid int not null default 0,               -- loans: gold paid back so far
  due date,
  reason text not null default '',
  status text not null default 'pending' check (status in ('pending', 'approved', 'declined', 'given', 'repaid')),
  decided_by uuid references profiles (id) on delete set null,
  decided_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists bank_requests_guild on bank_requests (guild_id, created_at desc);

-- Guild finder listing.
alter table guilds add column if not exists listed boolean not null default false;
alter table guilds add column if not exists faction text not null default '';
alter table guilds add column if not exists pitch text not null default '';
alter table guilds add column if not exists raid_times text not null default '';
alter table guilds add column if not exists wanted jsonb not null default '{}';     -- {"PRIEST": "high", "MAGE": "low"}
alter table guilds add column if not exists discord_invite text not null default '';
alter table guilds add column if not exists language text not null default 'English';

create table if not exists applications (
  id uuid primary key default gen_random_uuid(),
  guild_id uuid not null references guilds (id) on delete cascade,
  user_id uuid references profiles (id) on delete set null,
  character text not null,
  class text not null default '',
  level int not null default 0,
  spec text not null default '',
  about text not null default '',
  experience text not null default '',
  availability text not null default '',
  contact text not null default '',
  stage text not null default 'new' check (stage in ('new', 'talking', 'trial', 'accepted', 'declined')),
  notes text not null default '',
  announced boolean not null default false,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists applications_guild on applications (guild_id, stage);

-- PUG raids: open to anyone signed in, hosted by a guild (its Discord gets the post).
create table if not exists pug_raids (
  id uuid primary key default gen_random_uuid(),
  guild_id uuid references guilds (id) on delete set null,
  host uuid references profiles (id) on delete set null,
  host_character text not null default '',
  title text not null,
  instance text not null default '',
  starts_at timestamptz not null,
  size int not null default 20,
  min_level int not null default 1,
  region text not null default 'us',
  notes text not null default '',
  loot_rules text not null default 'Soft reserve (1)',
  status text not null default 'open' check (status in ('open', 'full', 'cancelled')),
  announced boolean not null default false,
  created_at timestamptz not null default now()
);
create index if not exists pug_raids_time on pug_raids (starts_at);
create table if not exists pug_signups (
  id bigserial primary key,
  pug_id uuid not null references pug_raids (id) on delete cascade,
  user_id uuid references profiles (id) on delete cascade,
  character text not null,
  class text not null default '',
  role text not null check (role in ('tank', 'healer', 'melee', 'ranged')),
  status text not null default 'signed' check (status in ('signed', 'bench', 'tentative')),
  reserve text not null default '',
  created_at timestamptz not null default now(),
  unique (pug_id, user_id)
);

alter table bank_requests enable row level security;
alter table applications enable row level security;
alter table pug_raids enable row level security;
alter table pug_signups enable row level security;

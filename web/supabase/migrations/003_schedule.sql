-- Warcrest website, update 3: the raid schedule (made on the site), sign-ups with bench and
-- absence, weekly series, and live Discord posts. Run once in Supabase. Safe to run again.

alter table guilds add column if not exists timezone text not null default 'America/New_York';
alter table guilds add column if not exists reset_weekday int not null default 2 check (reset_weekday between 0 and 6); -- 0 Sunday
alter table guilds add column if not exists remind_minutes int not null default 60;

-- "Every Thursday at 8 PM": raids made a few weeks ahead from this.
create table if not exists raid_series (
  id uuid primary key default gen_random_uuid(),
  guild_id uuid not null references guilds (id) on delete cascade,
  title text not null,
  instance text not null default '',
  weekday int not null check (weekday between 0 and 6),
  start_time text not null,                 -- "20:00", in the guild's time zone
  duration_min int not null default 180,
  split text not null default '',           -- "Group A", for guilds running more than one raid a night
  size int not null default 40,
  notes text not null default '',
  weeks_ahead int not null default 3,
  active boolean not null default true,
  created_by uuid references profiles (id) on delete set null,
  created_at timestamptz not null default now()
);

create table if not exists site_raids (
  id uuid primary key default gen_random_uuid(),
  guild_id uuid not null references guilds (id) on delete cascade,
  series_id uuid references raid_series (id) on delete set null,
  title text not null,
  instance text not null default '',
  starts_at timestamptz not null,
  duration_min int not null default 180,
  split text not null default '',
  size int not null default 40,
  notes text not null default '',
  status text not null default 'open' check (status in ('open', 'locked', 'cancelled')),
  created_by uuid references profiles (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (series_id, starts_at)
);
create index if not exists site_raids_guild on site_raids (guild_id, starts_at);

create table if not exists raid_signups (
  id bigserial primary key,
  raid_id uuid not null references site_raids (id) on delete cascade,
  guild_id uuid not null references guilds (id) on delete cascade,
  user_id uuid references profiles (id) on delete set null,
  character text not null,
  class text not null default '',
  role text not null check (role in ('tank', 'healer', 'melee', 'ranged')),
  status text not null check (status in ('signed', 'bench', 'tentative', 'absent')),
  note text not null default '',
  source text not null default 'web' check (source in ('web', 'discord')),
  updated_at timestamptz not null default now(),
  unique (raid_id, character)
);
create index if not exists raid_signups_raid on raid_signups (raid_id);

-- A sign-up change marks its raid changed, so the bot knows to update the Discord post.
create or replace function public.touch_raid() returns trigger
language plpgsql as $$
begin
  update site_raids set updated_at = now() where id = coalesce(new.raid_id, old.raid_id);
  return null;
end $$;
drop trigger if exists raid_signups_touch on raid_signups;
create trigger raid_signups_touch after insert or update or delete on raid_signups
  for each row execute function public.touch_raid();

-- The bot's posts: what it last showed, and whether it has sent the reminder.
alter table bot_posts add column if not exists content_hash text;
alter table bot_posts add column if not exists channel_id text;
alter table bot_posts add column if not exists reminded boolean not null default false;

alter table raid_series enable row level security;
alter table site_raids enable row level security;
alter table raid_signups enable row level security;

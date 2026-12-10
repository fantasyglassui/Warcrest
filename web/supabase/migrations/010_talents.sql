-- Talents: each class's talent tree as the game itself reported it (from the
-- add-on's /wc export, whichever guild uploads it), for the talent calculator,
-- and talent icons, cached.
create table if not exists talent_layouts (
  class text primary key,
  build text not null default '',
  data jsonb not null,
  updated_at timestamptz not null default now()
);
create table if not exists spell_icons (
  spell_id integer primary key,
  url text,
  fetched_at timestamptz not null default now()
);
alter table talent_layouts enable row level security;
alter table spell_icons enable row level security;

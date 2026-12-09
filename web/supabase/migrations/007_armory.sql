-- Armory: Blizzard's character pictures and item icons, cached.
create table if not exists character_media (
  region text not null,
  slug text not null,
  avatar text,
  inset text,
  main text,
  fetched_at timestamptz not null default now(),
  primary key (region, slug)
);
create table if not exists item_icons (
  item_id integer primary key,
  url text,
  fetched_at timestamptz not null default now()
);
alter table character_media enable row level security;
alter table item_icons enable row level security;

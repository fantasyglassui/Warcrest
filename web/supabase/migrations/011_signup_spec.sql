-- Sign up by spec: "Bram, Protection". Filled from the site's spec menu and the
-- Discord bot's spec picker; empty when nobody picked one.
alter table raid_signups add column if not exists spec text not null default '';

-- Discord bot: a channel for each kind of post, the names to show on the site,
-- the weekly recap, and join requests announced to officers. Safe to run again.
alter table guilds add column if not exists discord_server_name text not null default '';
alter table guilds add column if not exists discord_channel_name text not null default '';
alter table guilds add column if not exists discord_officer_channel_id text;
alter table guilds add column if not exists discord_officer_channel_name text not null default '';
alter table guilds add column if not exists discord_announce_channel_id text;
alter table guilds add column if not exists discord_announce_channel_name text not null default '';
alter table guilds add column if not exists discord_recap boolean not null default true;
alter table guilds add column if not exists discord_recap_at timestamptz;

-- Join requests are announced in the officers' channel once. Ones already waiting aren't.
do $$
begin
  if not exists (select 1 from information_schema.columns where table_name = 'join_requests' and column_name = 'announced') then
    alter table join_requests add column announced boolean not null default false;
    update join_requests set announced = true;
  end if;
end $$;

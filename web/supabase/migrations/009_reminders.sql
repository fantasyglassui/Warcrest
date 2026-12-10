-- How each player wants raid reminders from the Discord bot: pinged in the raid
-- channel (the default), by direct message, or not at all. Safe to run again.
alter table profiles add column if not exists discord_reminders text not null default 'channel'
  check (discord_reminders in ('channel', 'dm', 'off'));

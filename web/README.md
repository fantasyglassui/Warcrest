# Warcrest website

Three parts, all in this folder (none of it goes in the add-on download):

- `site/`: the website (Next.js). Discord sign-in, roster, raids and sign-ups, soft reserves, absences, DKP, PvP, rep and titles, uploads.
- `bot/`: the Discord bot. Posts raids with sign-up buttons and reminders; officer news (applications, join requests, absences) and announcements (PUGs, a Monday recap), each in the channel picked with `/warcrest channel`; `/help`, `/next`, `/raids`, `/away`, `/reserves`, `/loot`, `/dkp`, `/attendance`, `/armory`, `/pvp`, `/warcrest link|channel|status|recap`.
- `supabase/schema.sql`: the database. Run it once.
- The companion uploaders are in `site/public/` (served from the site's Upload page).

How data gets from the game to the site: in game, `/wc export` makes a code to paste on the site's Upload page. Warcrest also saves that code when you log out; the companion uploader (optional) sends it for you. Warcrest itself never goes online.

## Setting it up

### 1. Discord application (discord.com/developers/applications)
1. New Application, name it Warcrest.
2. OAuth2: add the redirect `https://<your-supabase-project>.supabase.co/auth/v1/callback`. Copy the Client ID and Client Secret.
3. Bot: Reset Token and copy it (that's `DISCORD_TOKEN`).
4. Invite the bot: OAuth2 > URL Generator > scopes `bot` and `applications.commands`, permissions View Channels and Send Messages. Open the link and pick your server.

### 2. Supabase
1. SQL Editor > New query > paste `supabase/schema.sql` > Run.
2. Authentication > Sign In / Providers > Discord: turn it on, paste the Client ID and Secret.
3. Authentication > URL Configuration: Site URL = your Railway site address; add `<site address>/auth/callback` to Redirect URLs.
4. Project Settings > API: copy the Project URL, the anon public key and the service_role key.

### 3. Railway
1. New Project > Deploy from GitHub repo > fantasyglassui/Warcrest.
2. The service: Settings > Root Directory = `web/site`. Variables: `NEXT_PUBLIC_SUPABASE_URL`, `NEXT_PUBLIC_SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY`, `SITE_URL`. Settings > Networking > Generate Domain (that address is `SITE_URL`).
3. New > GitHub repo again (same repo) for the bot: Root Directory = `web/bot`. Variables: `DISCORD_TOKEN`, `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`, `SITE_URL`.

### 4. Blizzard (optional: Battle.net linking, rosters, character pages)
1. develop.battle.net > API Access > Create Client. Redirect URL: `<site address>/bnet/callback`.
2. Run `supabase/migrations/002_blizzard.sql` in the SQL Editor.
3. Site variables: `BLIZZARD_CLIENT_ID`, `BLIZZARD_CLIENT_SECRET`, `BLIZZARD_REGION` (`us` or `eu`).
WoW: Forever uses the undocumented `profile-forever-{region}` namespace (`BLIZZARD_NAMESPACE_PREFIX` changes it). Characters are `first-surname`; there are no realms.

### 5. First use
1. Open the site, sign in with Discord, Add your guild (its exact in-game name).
2. In game: `/wc export`, copy, paste on the Upload page.
3. Settings: share the join code with the guild; in Discord, run `/warcrest link <join code>` in your raid channel.
4. Optional: Upload page > Make an upload key, and run the companion uploader.

## Developing
- Site: `cd site && npm install && cp .env.example .env.local` (fill it in), `npm run dev`. Tests: `npm test`.
- Bot: `cd bot && npm install`, set the variables, `npm start`. Tests: `npm test`.

import { botStatus, type BotChannel } from "@/lib/discordBot";
import type { Guild } from "@/lib/auth";
import { saveChannels, testChannel, disconnectDiscord, saveDiscord } from "@/app/g/[slug]/actions";

const KINDS = [
  ["raids", "Raids and reminders", "discord_channel_id", "Raid posts with sign-up buttons, and pings before the pull"],
  ["officers", "Officer news", "discord_officer_channel_id", "Applications, join requests and absences"],
  ["announcements", "Announcements", "discord_announce_channel_id", "PUG raids and the Monday recap"],
] as const;

function Options({ channels }: { channels: BotChannel[] }) {
  const groups = new Map<string, BotChannel[]>();
  for (const c of channels) groups.set(c.category, [...(groups.get(c.category) ?? []), c]);
  return <>{[...groups.entries()].map(([cat, list]) => (
    <optgroup key={cat} label={cat || "Channels"}>
      {list.map((c) => <option key={c.id} value={c.id}>#{c.name}{c.missing.length ? " (can't post here)" : ""}</option>)}
    </optgroup>
  ))}</>;
}

// Settings > Discord bot: connect in one click, pick channels, see what's wrong.
export default async function DiscordCard({ guild, slug, officer }: { guild: Guild & Record<string, any>; slug: string; officer: boolean }) {
  const linked = Boolean(guild.discord_server_id);
  const status = linked ? await botStatus(guild.discord_server_id!) : null;
  const ready = status && status.online && status.inServer ? status : null;
  const chosen = (col: string) => (guild[col] as string | null) ?? "";
  const problems: { text: string; href?: string; fix?: string }[] = [];
  if (linked && status && !status.online) problems.push({ text: "The bot isn't answering right now. It may be restarting; posts catch up when it's back." });
  if (linked && status?.online && !status.inServer) problems.push({ text: `The bot isn't in ${guild.discord_server_name || "your server"} any more.`, href: `/api/discord/add?slug=${slug}`, fix: "Add it again" });
  if (ready) {
    for (const [, label, col] of KINDS) {
      const id = chosen(col);
      if (!id) continue;
      const ch = ready.channels.find((c) => c.id === id);
      if (!ch) problems.push({ text: `${label}: that channel was deleted. Pick another.` });
      else if (ch.missing.length) problems.push({
        text: `${label}: the bot can't ${ch.missing.join(", ")} in #${ch.name}. In Discord, edit the channel › Permissions › add Warcrest and allow those.`,
        href: `https://discord.com/channels/${guild.discord_server_id}/${ch.id}`, fix: "Open the channel",
      });
    }
    if (!chosen("discord_channel_id")) problems.push({ text: "Pick a channel for raids below, so the bot knows where to post." });
    const raidCh = ready.channels.find((c) => c.id === chosen("discord_channel_id"));
    if (raidCh && !raidCh.missing.length && raidCh.threads === false) problems.push({
      text: `Raid posts can't get a thread for talk in #${raidCh.name}: the bot needs Create Public Threads and Send Messages in Threads. Adding the bot again asks for them.`,
      href: `/api/discord/add?slug=${slug}`, fix: "Add it again",
    });
  }
  return (
    <div className="card" id="discord">
      <h2>Discord bot</h2>
      <p className="muted small">The bot posts your raids with sign-up buttons, pings who&apos;s coming before the pull, tells officers about applications and absences, and answers <code>/next</code>, <code>/away</code>, <code>/loot</code>, <code>/dkp</code> and more.</p>
      {!linked && (
        <>
          <p><a className="btn primary" href={`/api/discord/add?slug=${slug}`}>Add Warcrest to Discord</a></p>
          <p className="faint small">Pick your server on Discord&apos;s page and you&apos;re sent back here, connected. You need Manage Server there. (Or, in Discord: <code>/warcrest link {guild.join_code}</code>.)</p>
        </>
      )}
      {linked && (
        <>
          <div className="dstatus">
            <span className={`dot ${!status?.online ? "bad" : !status.inServer || problems.length ? "warn" : ""}`} />
            <b>{guild.discord_server_name || "Your server"}</b>
            <span className="muted small">{!status?.online ? "bot not answering" : !status.inServer ? "bot not in the server" : problems.length ? "needs attention" : "all good"}</span>
          </div>
          {problems.length > 0 && <ul className="problems">{problems.map((p, i) => (
            <li key={i}>{p.text}{p.href && <> <a className="btn small" href={p.href} target={p.href.startsWith("http") ? "_blank" : undefined} rel="noopener noreferrer">{p.fix}</a></>}</li>
          ))}</ul>}
          {officer && ready && (
            <form action={saveChannels} className="channels">
              <input type="hidden" name="slug" value={slug} />
              {KINDS.map(([kind, label, col, what]) => (
                <div key={kind} className="chrow">
                  <div><b className="small">{label}</b><div className="faint small">{what}</div></div>
                  <div className="row" style={{ display: "flex", gap: 6 }}>
                    <select name={kind} defaultValue={chosen(col)}>
                      <option value="">{kind === "raids" ? "Pick a channel" : "Same as raids"}</option>
                      <Options channels={ready.channels} />
                    </select>
                    <button className="btn small" formAction={testChannel} name="kind" value={kind} title="Post a test message there (save first)">Test</button>
                  </div>
                </div>
              ))}
              <div className="row" style={{ display: "flex", justifyContent: "space-between", marginTop: 8 }}>
                <button className="btn small primary">Save channels</button>
                <button className="btn small" formAction={disconnectDiscord}>Disconnect</button>
              </div>
            </form>
          )}
          {officer && (
            <form action={saveDiscord} className="row" style={{ marginTop: 10, flexWrap: "wrap", gap: 10 }}>
              <input type="hidden" name="slug" value={slug} />
              <label className="small"><input type="checkbox" name="discord_recap" defaultChecked={guild.discord_recap !== false} /> Weekly recap on Mondays</label>
              <label className="small">Ping sign-ups <input name="remind_minutes" type="number" min={0} max={240} defaultValue={guild.remind_minutes ?? 60} style={{ width: 64 }} /> minutes before</label>
              <button className="btn small">Save</button>
            </form>
          )}
        </>
      )}
    </div>
  );
}

import Link from "next/link";
import { guildFor, latestExport } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { className, num, ago, when } from "@/lib/format";
import { characterSlug, classToken, displayName } from "@/lib/blizzard";
import { characterProfile, type Character } from "@/lib/characters";
import Name from "@/components/Name";
import PaperDoll from "@/components/PaperDoll";
import { picturesFor, iconsFor } from "@/lib/armory";
import LootWon from "@/components/LootWon";
import { lootFor } from "@/lib/lootWon";

export default async function CharacterPage({ params }: { params: Promise<{ slug: string; char: string }> }) {
  const { slug, char } = await params;
  const { guild } = await guildFor(slug);
  const cslug = characterSlug(decodeURIComponent(char));
  const first = cslug.split("-")[0];
  const [prof, ex, { data: known }, { data: hist }] = await Promise.all([
    characterProfile(guild.region, cslug),
    latestExport(guild),
    admin().from("characters").select("*").eq("region", guild.region).eq("slug", cslug).maybeSingle<Character>(),
    admin().from("loot_history").select("character, item, item_id, boss, response, source, awarded_at").eq("guild_id", guild.id).ilike("character", first).limit(200),
  ]);
  const s = prof?.summary ?? null;
  const gear = prof?.equipment?.equipped_items ?? [];
  const [pics, icons] = await Promise.all([
    s || known ? picturesFor(guild.region, [cslug]) : Promise.resolve(new Map()),
    iconsFor(gear.map((g) => g.item?.id ?? 0)),
  ]);
  const member = ex?.data.roster.find((m) => characterSlug(m.surname ? `${m.name}-${m.surname}` : m.name) === cslug)
    ?? ex?.data.roster.find((m) => m.name.toLowerCase() === first && !m.surname);
  const short = member?.name ?? displayName(first);
  const won = lootFor(short, hist ?? [], ex?.data.loot ?? []);
  const lootIcons = await iconsFor(won.slice(0, 60).map((r) => r.itemId ?? 0).filter((id) => id > 0));
  const kills = ex ? ex.data.kills.filter((k) => k.killingBlow === short) : [];
  const deaths = ex ? ex.data.deaths.filter((d) => d.who === short && d.kind === "pvp") : [];
  const achievements = ex ? ex.data.achievements.filter((a) => a.name === short).slice(-10).reverse() : [];
  const cls = member?.class || classToken(s?.character_class?.name) || known?.class || "";
  const name = known?.name || displayName(cslug);
  const levels = gear.map((g) => g.level?.value ?? 0).filter((n) => n > 0);
  const ilvl = s?.equipped_item_level ?? known?.item_level ?? (levels.length ? Math.round(levels.reduce((a, b) => a + b, 0) / levels.length) : null);
  const title = member?.title || s?.active_title?.display_string?.replace("{name}", "").replace(/\s+/g, " ").trim();
  if (!s && !member && !known) {
    return (<div className="card"><h2>Character not found</h2><p className="muted">Neither the add-on nor Blizzard's armory knows {displayName(cslug)}. <Link href={`/g/${slug}/roster`}>Back to the roster</Link></p></div>);
  }
  return (
    <>
      <div className="head">
        <div>
          <div className="label"><Link href={`/g/${slug}/roster`}>Roster</Link></div>
          <h1><Name name={name} cls={cls} title={title} /></h1>
          <div className="muted">Level {s?.level ?? member?.level ?? known?.level} {s?.race?.name ?? known?.race ?? ""} {className(cls)}{(s?.guild?.name ?? known?.guild_name) ? ` · <${s?.guild?.name ?? known?.guild_name}>` : ""}</div>
        </div>
        {s && <a className="btn small" target="_blank" rel="noopener" href={`https://worldofwarcraft.blizzard.com/en-${guild.region === "eu" ? "gb" : "us"}/forever/${guild.region}/armory/character/${cslug}`}>Armory</a>}
      </div>
      <div className="grid cols-3" style={{ marginBottom: 14 }}>
        {ilvl ? <div className="card"><div className="label">Item level</div><div style={{ fontSize: 26, fontWeight: 700 }}>{ilvl}</div></div>
          : <div className="card"><div className="label">Gear</div><div style={{ fontSize: 26, fontWeight: 700 }}>{gear.filter((g) => g.slot?.type !== "SHIRT" && g.slot?.type !== "TABARD").length}</div><div className="muted small">pieces worn</div></div>}
        <div className="card"><div className="label">DKP</div><div style={{ fontSize: 26, fontWeight: 700 }}>{member ? num(member.dkp) : "–"}</div><div className="muted small">{member ? `${member.rank} · ${member.repRank}` : "Not in the last upload"}</div></div>
        <div className="card"><div className="label">PvP</div><div style={{ fontSize: 26, fontWeight: 700 }}>{kills.length} / {deaths.length}</div><div className="muted small">killing blows / deaths (last upload)</div></div>
      </div>
      <div style={{ marginBottom: 14 }}>
        <PaperDoll gear={gear} pictures={pics.get(cslug)} cls={cls} icons={icons} name={name} />
        <p className="faint small" style={{ marginTop: 6 }}>
          {gear.length ? null : s ? "No gear on Blizzard's armory. " : "Blizzard's armory has nothing for this character (it shows characters from level 10). "}
          {prof?.fetched_at ? `From Blizzard ${ago(prof.fetched_at)}. ` : ""}Hover an item for its details.
        </p>
        <LootWon rows={won} icons={lootIcons} timezone={guild.timezone} />
      </div>
      <div className="grid cols-2">
        <>
          <div className="card">
            <h2>Recent achievements</h2>
            {achievements.length ? <ul>{achievements.map((a, i) => <li key={i}>{a.achievement}{a.title ? <span className="muted"> (title: {a.title})</span> : null} <span className="faint small">{when(a.t)}</span></li>)}</ul> : <p className="muted small">None in the last upload.</p>}
          </div>
          {member && (
            <div className="card">
              <h2>In the guild</h2>
              <p className="small">Rank <b>{member.rank}</b>{member.since ? <> · member since {when(member.since)}</> : null}{member.main && member.main !== member.name ? <> · alt of {member.main}</> : null}</p>
              <p className="small">Rep <b>{num(member.rep)}</b> ({member.repRank}) · {member.online ? <span className="good">Online</span> : `seen ${member.offlineDays < 1 ? "today" : `${Math.floor(member.offlineDays)} days ago`}`}</p>
            </div>
          )}
        </>
      </div>
    </>
  );
}

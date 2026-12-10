import Link from "next/link";
import { notFound } from "next/navigation";
import { admin } from "@/lib/supabase/admin";
import { className, ago } from "@/lib/format";
import { characterSlug, classToken, displayName, REGIONS, type Region } from "@/lib/blizzard";
import { characterProfile, type Character } from "@/lib/characters";
import { picturesFor, iconsFor } from "@/lib/armory";
import Name from "@/components/Name";
import PaperDoll from "@/components/PaperDoll";
import LootWon from "@/components/LootWon";
import { latestExport, type Guild } from "@/lib/auth";
import { lootFor } from "@/lib/lootWon";

// Any WoW: Forever character, armory style. Everything here is public on Blizzard's armory too.
export default async function Armory({ params }: { params: Promise<{ region: string; char: string }> }) {
  const { region: r, char } = await params;
  if (!REGIONS.includes(r as Region)) notFound();
  const region = r as Region;
  const slug = characterSlug(decodeURIComponent(char));
  const [prof, { data: known }] = await Promise.all([
    characterProfile(region, slug),
    admin().from("characters").select("*").eq("region", region).eq("slug", slug).limit(1).maybeSingle<Character>(),
  ]);
  const s = prof?.summary ?? null;
  if (!s && !known) {
    return (
      <main className="main" style={{ margin: "0 auto" }}>
        <div className="card"><h2>Character not found</h2><p className="muted">Blizzard's armory has no {displayName(slug)} in {region === "eu" ? "Europe" : "the Americas"}. It shows characters from level 10.</p></div>
      </main>
    );
  }
  const gear = prof?.equipment?.equipped_items ?? [];
  const [pics, icons] = await Promise.all([picturesFor(region, [slug]), iconsFor(gear.map((g) => g.item?.id ?? 0))]);
  const cls = classToken(s?.character_class?.name) || known?.class || "";
  const name = known?.name || displayName(slug);
  const title = s?.active_title?.display_string?.replace("{name}", "").replace(/\s+/g, " ").trim();
  const guildName = s?.guild?.name ?? known?.guild_name;
  const { data: onSite } = guildName
    ? await admin().from("guilds").select("*").eq("region", region).ilike("name", guildName).limit(1).maybeSingle<Guild>()
    : { data: null };
  // Loot won with the guild, when the guild is on the site and its pages are public.
  let won = null as ReturnType<typeof lootFor> | null;
  let lootIcons = new Map<number, string>();
  if (onSite?.public) {
    const [ex, { data: hist }] = await Promise.all([
      latestExport(onSite),
      admin().from("loot_history").select("character, item, item_id, boss, response, source, awarded_at").eq("guild_id", onSite.id).ilike("character", name).limit(200),
    ]);
    won = lootFor(name, hist ?? [], ex?.data.loot ?? []);
    lootIcons = await iconsFor(won.slice(0, 60).map((r) => r.itemId ?? 0).filter((id) => id > 0));
  }
  return (
    <main className="main" style={{ margin: "0 auto" }}>
      <div className="head">
        <div>
          <div className="label">Armory · {region.toUpperCase()}</div>
          <h1><Name name={name} cls={cls} title={title} /></h1>
          <div className="muted">
            Level {s?.level ?? known?.level} {s?.race?.name ?? known?.race ?? ""} {className(cls)}
            {guildName ? <> · {onSite ? <Link href={`/g/${onSite.slug}`}>&lt;{guildName}&gt;</Link> : `<${guildName}>`}</> : null}
          </div>
        </div>
        {s && <a className="btn small" target="_blank" rel="noopener" href={`https://worldofwarcraft.blizzard.com/en-${region === "eu" ? "gb" : "us"}/forever/${region}/armory/character/${slug}`}>Blizzard's armory</a>}
      </div>
      <PaperDoll gear={gear} pictures={pics.get(slug)} cls={cls} icons={icons} name={name} />
      <p className="faint small" style={{ marginTop: 6 }}>
        {gear.length ? null : "No gear on Blizzard's armory. "}
        {prof?.fetched_at ? `From Blizzard ${ago(prof.fetched_at)}. ` : ""}Hover an item for its details.
      </p>
      {won && <LootWon rows={won} icons={lootIcons} timezone={onSite?.timezone} />}
    </main>
  );
}

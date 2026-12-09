import Link from "next/link";
import { notFound } from "next/navigation";
import { guildFor, atLeast, latestExport } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import GroupBoard from "@/components/GroupBoard";
import { signupsFor, dateIn, timeIn, ROLES, ROLE_NAME, type SiteRaid } from "@/lib/schedule";
import { targetsFor, type Targets } from "@/lib/autosplit";
import { className } from "@/lib/format";
import { saveGroups, setRaidTemplate } from "../../../plan-actions";

type Comp = { id: string; name: string; size: number; targets: Targets; classes: Record<string, number> };

export default async function Groups({ params, searchParams }: { params: Promise<{ slug: string; id: string }>; searchParams: Promise<{ ok?: string; error?: string }> }) {
  const { slug, id } = await params;
  const q = await searchParams;
  const { guild, role } = await guildFor(slug);
  const tz = guild.timezone || "America/New_York";
  const db = admin();
  const { data: raid } = await db.from("site_raids").select("*").eq("id", id).eq("guild_id", guild.id).maybeSingle<SiteRaid & { template_id: string | null }>();
  if (!raid) notFound();
  const officer = role ? atLeast(role, "officer") : false;
  const [signups, ex, { data: saved }, { data: comps }] = await Promise.all([
    signupsFor([raid.id]), latestExport(guild),
    db.from("raid_groups").select("layout").eq("raid_id", raid.id).maybeSingle<{ layout: { groups: string[][]; bench: string[] } }>(),
    db.from("comp_templates").select("*").eq("guild_id", guild.id).order("name"),
  ]);
  const roster = new Map((ex?.data.roster ?? []).map((m) => [m.name.toLowerCase(), m.class]));
  const players = signups.filter((s) => s.status === "signed" || s.status === "bench").map((s) => ({
    character: s.character, role: s.role, class: (s.class || roster.get(s.character.toLowerCase()) || roster.get(s.character.split(" ")[0].toLowerCase()) || "").toUpperCase(),
  }));
  const templates = (comps ?? []) as Comp[];
  const tpl = templates.find((t) => t.id === raid.template_id);
  const want: Targets = tpl?.targets ?? targetsFor(raid.size);
  const signed = signups.filter((s) => s.status === "signed");
  const have = Object.fromEntries(ROLES.map((r) => [r, signed.filter((s) => s.role === r).length])) as Targets;
  const classCount = new Map<string, number>();
  for (const p of players.filter((p) => signed.some((s) => s.character === p.character))) classCount.set(p.class, (classCount.get(p.class) ?? 0) + 1);
  return (
    <>
      <div className="head">
        <div>
          <div className="label"><Link href={`/g/${slug}/r/${raid.id}`}>{raid.title}</Link></div>
          <h1>Parties and comp</h1>
          <div className="muted">{dateIn(raid.starts_at, tz)} at {timeIn(raid.starts_at, tz)} · {raid.size}-man</div>
        </div>
        <Link className="btn small" href={`/g/${slug}/r/${raid.id}/plan`}>Boss plans</Link>
      </div>
      {q.ok && <p className="notice">{q.ok}</p>}
      {q.error && <p className="notice error">{q.error}</p>}
      <div className="grid cols-2" style={{ marginBottom: 14 }}>
        <div className="card">
          <h2>Comp {tpl ? <span className="muted">· {tpl.name}</span> : <span className="muted">· standard {raid.size}-man</span>}</h2>
          <table><tbody>{ROLES.map((r) => (
            <tr key={r}><td>{ROLE_NAME[r]}</td><td className="num">{have[r]} / {want[r]}</td>
              <td className={have[r] >= want[r] ? "good small" : "bad small"}>{have[r] >= want[r] ? "ok" : `${want[r] - have[r]} short`}</td></tr>))}
            {tpl && Object.entries(tpl.classes).map(([c, n]) => (
              <tr key={c}><td>{className(c)}</td><td className="num">{classCount.get(c) ?? 0} / {n}</td>
                <td className={(classCount.get(c) ?? 0) >= n ? "good small" : "bad small"}>{(classCount.get(c) ?? 0) >= n ? "ok" : "short"}</td></tr>))}
          </tbody></table>
          {officer && (
            <form action={setRaidTemplate} className="row" style={{ marginTop: 8 }}>
              <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={raid.id} />
              <select name="template" defaultValue={raid.template_id ?? ""}><option value="">Standard {raid.size}-man</option>{templates.map((t) => <option key={t.id} value={t.id}>{t.name}</option>)}</select>
              <button className="btn small">Use</button>
              <Link className="small" href={`/g/${slug}/comps`}>Edit templates</Link>
            </form>
          )}
        </div>
        <div className="card">
          <h2>Classes signed up</h2>
          <p className="small">{[...classCount.entries()].sort((a, b) => b[1] - a[1]).map(([c, n]) => `${className(c) || "Unknown"} ${n}`).join(" · ") || <span className="muted">Nobody yet.</span>}</p>
          <p className="muted small">Numbers on parties are tanks / healers / melee / ranged.</p>
        </div>
      </div>
      <GroupBoard players={players} initial={saved?.layout ?? { groups: [], bench: [] }} size={raid.size} canEdit={officer} action={saveGroups} slug={slug} raidId={raid.id} />
    </>
  );
}

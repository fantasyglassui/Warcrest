import Link from "next/link";
import { guildFor } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import Name from "@/components/Name";
import { raidsBetween, signupsFor, zonedDate, zonedToUtc, addDays, timeIn, dateIn, materializeSeries, ROLES, ROLE_NAME } from "@/lib/schedule";
import { autoSplit, targetsFor, type Fit, type Level, type SplitPlayer, type Targets } from "@/lib/autosplit";
import { applySplit } from "../plan-actions";

const LEVELS = ["Off", "Low", "Normal", "High"];
const lvl = (v: string | undefined, d: Level): Level => (["0", "1", "2", "3"].includes(v ?? "") ? (Number(v) as Level) : d);

export default async function Split({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<Record<string, string | undefined>> }) {
  const { slug } = await params;
  const q = await searchParams;
  const { guild } = await guildFor(slug, "officer");
  const tz = guild.timezone || "America/New_York";
  await materializeSeries(guild.id, tz);
  const today = zonedDate(new Date(), tz).date;
  const date = /^\d{4}-\d{2}-\d{2}$/.test(q.date ?? "") ? q.date! : today;
  const db = admin();
  const raids = (await raidsBetween(guild.id, zonedToUtc(date, "00:00", tz), zonedToUtc(addDays(date, 1), "06:00", tz))).filter((r) => r.status !== "cancelled");
  const fit = (["template", "role", "anyone"].includes(q.fit ?? "") ? q.fit : "role") as Fit;
  const goals = { priority: lvl(q.priority, 2), loot: lvl(q.loot, 2), fair: lvl(q.fair, 2) };
  const priorityText = q.names ?? (guild as { split_priority?: string }).split_priority ?? "";
  const vip = new Set(priorityText.split(/[\n,]/).map((s) => s.trim().toLowerCase()).filter(Boolean));
  const [signups, { data: tpls }, { data: reserves }, { data: benchRows }] = await Promise.all([
    signupsFor(raids.map((r) => r.id)),
    db.from("comp_templates").select("id, targets, size").eq("guild_id", guild.id),
    raids.length ? db.from("site_reserves").select("raid_id, character, item").in("raid_id", raids.map((r) => r.id)) : Promise.resolve({ data: [] }),
    db.from("raid_signups").select("character").eq("guild_id", guild.id).eq("status", "bench").gte("updated_at", new Date(Date.now() - 28 * 86400000).toISOString()),
  ]);
  const benched = new Map<string, number>();
  for (const b of benchRows ?? []) benched.set(b.character.toLowerCase(), (benched.get(b.character.toLowerCase()) ?? 0) + 1);
  const wants = new Map<string, string[]>();
  for (const r of reserves ?? []) wants.set(r.character.toLowerCase(), [...(wants.get(r.character.toLowerCase()) ?? []), r.item]);
  const tplById = new Map(((tpls ?? []) as { id: string; targets: Targets }[]).map((t) => [t.id, t.targets]));
  const splitRaids = raids.map((r) => ({ id: r.id, size: r.size, targets: tplById.get((r as { template_id?: string }).template_id ?? "") ?? targetsFor(r.size) }));
  const players: SplitPlayer[] = signups.filter((s) => s.status === "signed").map((s) => ({
    character: s.character, role: s.role, class: s.class, from: s.raid_id,
    priority: vip.has(s.character.toLowerCase()), benched: benched.get(s.character.toLowerCase()) ?? 0, wants: wants.get(s.character.toLowerCase()) ?? [],
  }));
  const result = q.run && raids.length ? autoSplit(splitRaids, players, fit, goals) : null;
  const title = (id: string) => { const r = raids.find((x) => x.id === id)!; return `${r.title}${r.split ? ` · ${r.split}` : ""}`; };
  return (
    <>
      <div className="head"><div><div className="label">Raids &amp; loot</div><h1>Auto split</h1></div></div>
      {q.ok && <p className="notice">{q.ok}</p>}
      {q.error && <p className="notice error">{q.error}</p>}
      <p className="muted small">Share everyone signed up for a night's raids between them: seats filled by each raid's comp template, loot wishes (soft reserves) spread out, your priority players first, and whoever sat out lately gets a seat before others.</p>
      <form className="card list" style={{ marginBottom: 14 }}>
        <input type="hidden" name="run" value="1" />
        <div className="row" style={{ display: "flex", gap: 8, flexWrap: "wrap" }}>
          <label className="small">Night <input type="date" name="date" defaultValue={date} /></label>
          <label className="small">Fill seats with <select name="fit" defaultValue={fit}>
            <option value="template">the template's roles only</option><option value="role">same role first, extras if seats are free</option><option value="anyone">anyone</option></select></label>
          {(["priority", "loot", "fair"] as const).map((k) => (
            <label key={k} className="small">{k === "priority" ? "Priority players" : k === "loot" ? "Spread loot" : "Nobody sits out twice"}
              <select name={k} defaultValue={goals[k]}>{LEVELS.map((l, i) => <option key={i} value={i}>{l}</option>)}</select></label>
          ))}
        </div>
        <label className="small">Priority players (one per line or comma-separated)<textarea name="names" rows={2} defaultValue={priorityText} /></label>
        <button className="btn primary">Work out the split</button>
      </form>
      {raids.length === 0 && <p className="muted">No raids planned on {date}. <Link href={`/g/${slug}/schedule`}>Plan some</Link>.</p>}
      {raids.length > 0 && !result && <p className="muted">{raids.length} raid{raids.length === 1 ? "" : "s"} on {dateIn(raids[0].starts_at, tz)} with {players.length} signed up.</p>}
      {result && (
        <>
          <div className="grid cols-3">
            {raids.map((r) => (
              <div key={r.id} className="card">
                <h2><Link href={`/g/${slug}/r/${r.id}`}>{title(r.id)}</Link></h2>
                <div className="muted small">{timeIn(r.starts_at, tz)} · {result.raids[r.id].length}/{r.size}</div>
                {ROLES.map((role) => {
                  const list = result.raids[r.id].filter((p) => p.role === role);
                  return list.length ? <div key={role} style={{ marginTop: 6 }}><div className="label">{ROLE_NAME[role]} {list.length}</div>
                    {list.map((p) => <div key={p.character} className="small"><Name name={p.character} cls={p.class} />{p.priority ? " ★" : ""}{p.from !== r.id ? <span className="faint"> (moved)</span> : null}</div>)}</div> : null;
                })}
              </div>
            ))}
            <div className="card">
              <h2>Bench ({result.bench.length})</h2>
              {result.bench.map((p) => <div key={p.character} className="small"><Name name={p.character} cls={p.class} /> <span className="faint">{p.role}</span></div>)}
              {result.notes.length > 0 && <ul className="small muted">{result.notes.map((n, i) => <li key={i}>{n.replace(/^[0-9a-f-]{36}/, (id) => title(id))}</li>)}</ul>}
            </div>
          </div>
          <form action={applySplit} className="row" style={{ marginTop: 12 }}>
            <input type="hidden" name="slug" value={slug} />
            <input type="hidden" name="priority" value={priorityText} />
            <input type="hidden" name="plan" value={JSON.stringify({ raids: Object.fromEntries(Object.entries(result.raids).map(([k, v]) => [k, v.map((p) => p.character)])), bench: result.bench.map((p) => p.character) })} />
            <button className="btn primary">Save this split</button>
            <span className="muted small">Moves sign-ups between the raids and puts the bench on Bench. Discord posts update on their own.</span>
          </form>
        </>
      )}
    </>
  );
}

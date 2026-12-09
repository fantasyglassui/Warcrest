import Link from "next/link";
import { admin } from "@/lib/supabase/admin";
import { currentUser } from "@/lib/auth";
import PublicHead from "@/components/PublicHead";
import LocalTime from "@/components/LocalTime";
import { createPug } from "../community-actions";

type Pug = { id: string; title: string; instance: string; starts_at: string; size: number; min_level: number; region: string; status: string; loot_rules: string; host_character: string; guilds: { name: string } | null };

export default async function Pugs({ searchParams }: { searchParams: Promise<{ ok?: string; error?: string; region?: string }> }) {
  const q = await searchParams;
  const user = await currentUser();
  const db = admin();
  let query = db.from("pug_raids").select("id, title, instance, starts_at, size, min_level, region, status, loot_rules, host_character, guilds(name)")
    .neq("status", "cancelled").gte("starts_at", new Date(Date.now() - 2 * 3600_000).toISOString()).order("starts_at").limit(100);
  if (q.region === "us" || q.region === "eu") query = query.eq("region", q.region);
  const { data } = await query;
  const pugs = (data ?? []) as unknown as Pug[];
  const { data: counts } = pugs.length ? await db.from("pug_signups").select("pug_id").in("pug_id", pugs.map((p) => p.id)).eq("status", "signed") : { data: [] };
  const n = (id: string) => (counts ?? []).filter((c) => c.pug_id === id).length;
  const { data: myGuilds } = user ? await db.from("guild_members").select("role, guilds(slug, name)").eq("user_id", user.id).in("role", ["officer", "owner"]) : { data: [] };
  const hostable = (myGuilds ?? []) as unknown as { guilds: { slug: string; name: string } }[];
  return (
    <main className="main" style={{ margin: "0 auto" }}>
      <PublicHead label="WoW: Forever" title="PUG raids">
        <form className="row"><select name="region" defaultValue={q.region ?? ""}><option value="">All regions</option><option value="us">Americas</option><option value="eu">Europe</option></select><button className="btn small">Show</button></form>
      </PublicHead>
      {q.ok && <p className="notice">{q.ok}</p>}
      {q.error && <p className="notice error">{q.error}</p>}
      <div className="card scroll" style={{ padding: 0, marginBottom: 14 }}>
        <table>
          <thead><tr><th>When (your time)</th><th>Raid</th><th>Host</th><th className="num">Signed</th><th>Loot</th></tr></thead>
          <tbody>{pugs.map((p) => (
            <tr key={p.id}>
              <td className="small"><LocalTime iso={p.starts_at} /></td>
              <td><Link href={`/pugs/${p.id}`}><b>{p.title}</b></Link>{p.instance ? <span className="muted small"> · {p.instance}</span> : null}{p.min_level > 1 ? <span className="faint small"> · {p.min_level}+</span> : null} <span className="faint small">{p.region.toUpperCase()}</span>{p.status === "full" && <span className="pill decline" style={{ marginLeft: 6 }}>full</span>}</td>
              <td className="small">{p.host_character}{p.guilds ? <span className="muted"> &lt;{p.guilds.name}&gt;</span> : null}</td>
              <td className="num">{n(p.id)}/{p.size}</td><td className="small muted">{p.loot_rules}</td>
            </tr>))}</tbody>
        </table>
        {pugs.length === 0 && <p className="muted" style={{ padding: 14 }}>No PUG raids coming up. Host one below.</p>}
      </div>
      <div className="card">
        <h2>Host a PUG raid</h2>
        {!user ? <p><a className="btn primary" href="/login?next=%2Fpugs">Sign in with Discord to host</a></p> : (
          <form action={createPug} className="list">
            <div className="row" style={{ display: "flex", gap: 8 }}><input name="title" placeholder="Name, like ZG speed run" required /><input name="instance" placeholder="Instance" /><input name="character" placeholder="Your character" required /></div>
            <div className="row" style={{ display: "flex", gap: 8 }}>
              <input type="date" name="date" required /><input type="time" name="time" defaultValue="20:00" required />
              <select name="tz" defaultValue="America/New_York"><option value="America/New_York">Eastern</option><option value="America/Chicago">Central</option><option value="America/Denver">Mountain</option><option value="America/Los_Angeles">Pacific</option><option value="Europe/London">UK</option><option value="Europe/Paris">Central Europe</option></select>
            </div>
            <div className="row" style={{ display: "flex", gap: 8 }}>
              <label className="small">Size <input type="number" name="size" defaultValue={20} min={5} max={40} /></label>
              <label className="small">Min level <input type="number" name="min_level" defaultValue={60} min={1} max={60} /></label>
              <label className="small">Region <select name="region"><option value="us">Americas</option><option value="eu">Europe</option></select></label>
              <label className="small">Loot <input name="loot" defaultValue="Soft reserve (1)" /></label>
            </div>
            {hostable.length > 0 && <label className="small">Post it in your guild's Discord <select name="guild" defaultValue=""><option value="">No</option>{hostable.map((h) => <option key={h.guilds.slug} value={h.guilds.slug}>{h.guilds.name}</option>)}</select></label>}
            <textarea name="notes" rows={2} placeholder="Notes: requirements, meeting point" />
            <button className="btn primary">List it</button>
          </form>
        )}
      </div>
    </main>
  );
}

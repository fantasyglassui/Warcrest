import { notFound } from "next/navigation";
import { admin } from "@/lib/supabase/admin";
import { currentUser } from "@/lib/auth";
import Name from "@/components/Name";
import PublicHead from "@/components/PublicHead";
import LocalTime from "@/components/LocalTime";
import { className } from "@/lib/format";
import { pugSignUp, pugLeave, pugStatus } from "../../community-actions";

type S = { id: number; user_id: string; character: string; class: string; role: string; status: string; reserve: string };
const ROLE_NAME: Record<string, string> = { tank: "Tanks", healer: "Healers", melee: "Melee", ranged: "Ranged" };

export default async function PugPage({ params, searchParams }: { params: Promise<{ id: string }>; searchParams: Promise<{ ok?: string; error?: string }> }) {
  const { id } = await params;
  const q = await searchParams;
  const db = admin();
  const { data: p } = await db.from("pug_raids").select("*, guilds(name)").eq("id", id).maybeSingle();
  if (!p) notFound();
  const user = await currentUser();
  const { data } = await db.from("pug_signups").select("*").eq("pug_id", id).order("created_at");
  const list = (data ?? []) as S[];
  const me = list.find((s) => s.user_id === user?.id);
  const host = user?.id === p.host;
  const signed = list.filter((s) => s.status === "signed");
  const { data: myChars } = user ? await db.from("characters").select("name, class").eq("user_id", user.id).order("level", { ascending: false }).limit(10) : { data: [] };
  const reserves = new Map<string, string[]>();
  for (const s of list) if (s.reserve) reserves.set(s.reserve.toLowerCase(), [...(reserves.get(s.reserve.toLowerCase()) ?? []), s.character]);
  return (
    <main className="main" style={{ margin: "0 auto", maxWidth: 1000 }}>
      <PublicHead label="PUG raid" title={p.title}>
        <span className={`pill ${p.status === "open" ? "accept" : "decline"}`}>{p.status}</span>
      </PublicHead>
      {q.ok && <p className="notice">{q.ok}</p>}
      {q.error && <p className="notice error">{q.error}</p>}
      <div className="card" style={{ marginBottom: 14 }}>
        <div><b><LocalTime iso={p.starts_at} /></b> · {p.size}-man{p.instance ? ` · ${p.instance}` : ""}{p.min_level > 1 ? ` · level ${p.min_level}+` : ""} · {p.region.toUpperCase()}</div>
        <div className="muted small">Hosted by {p.host_character}{p.guilds ? ` <${p.guilds.name}>` : ""} · Loot: {p.loot_rules}</div>
        {p.notes && <p className="small" style={{ whiteSpace: "pre-wrap" }}>{p.notes}</p>}
      </div>
      {user && p.status !== "cancelled" && (
        <div className="card" style={{ marginBottom: 14 }}>
          <h2>{me ? `You're ${me.status === "signed" ? "signed up" : me.status} as ${me.character}` : "Join"}</h2>
          <form action={pugSignUp} className="row">
            <input type="hidden" name="id" value={id} />
            <input name="character" list="mychars" defaultValue={me?.character ?? myChars?.[0]?.name ?? ""} placeholder="Character" required />
            <datalist id="mychars">{(myChars ?? []).map((c) => <option key={c.name} value={c.name} />)}</datalist>
            <select name="class" defaultValue={me?.class ?? myChars?.[0]?.class ?? ""}><option value="">Class</option>{["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"].map((c) => <option key={c} value={c}>{className(c)}</option>)}</select>
            <select name="role" defaultValue={me?.role ?? "ranged"}><option value="tank">Tank</option><option value="healer">Healer</option><option value="melee">Melee</option><option value="ranged">Ranged</option></select>
            <input name="reserve" defaultValue={me?.reserve ?? ""} placeholder="Soft reserve (one item)" />
            <button className="btn primary" name="status" value="signed">Sign up</button>
            <button className="btn" name="status" value="tentative">Tentative</button>
          </form>
          {me && <form action={pugLeave} style={{ marginTop: 6 }}><input type="hidden" name="id" value={id} /><button className="btn small">Leave</button></form>}
        </div>
      )}
      {!user && <p><a className="btn primary" href={`/login?next=${encodeURIComponent(`/pugs/${id}`)}`}>Sign in with Discord to join</a></p>}
      <div className="grid cols-2">
        <div className="card">
          <h2>Signed up ({signed.length}/{p.size})</h2>
          {["tank", "healer", "melee", "ranged"].map((r) => {
            const l = signed.filter((s) => s.role === r);
            return l.length ? <div key={r} style={{ marginBottom: 8 }}><div className="label">{ROLE_NAME[r]} {l.length}</div>
              {l.map((s) => <div key={s.id} className="small"><Name name={s.character} cls={s.class} />{host && <form action={pugLeave} style={{ display: "inline" }}><input type="hidden" name="id" value={id} /><input type="hidden" name="user" value={s.user_id} /><button className="btn small" style={{ padding: "0 6px", marginLeft: 6 }}>×</button></form>}</div>)}</div> : null;
          })}
          {list.filter((s) => s.status !== "signed").length > 0 && <p className="small muted">Bench / tentative: {list.filter((s) => s.status !== "signed").map((s) => s.character).join(", ")}</p>}
        </div>
        <div className="card">
          <h2>Soft reserves</h2>
          {reserves.size === 0 && <p className="muted small">None yet.</p>}
          <table><tbody>{[...reserves.entries()].map(([k, who]) => <tr key={k}><td>{list.find((s) => s.reserve.toLowerCase() === k)?.reserve}{who.length > 1 && <span className="pill decline" style={{ marginLeft: 6 }}>contested</span>}</td><td className="small">{who.join(", ")}</td></tr>)}</tbody></table>
        </div>
      </div>
      {host && (
        <form action={pugStatus} className="row" style={{ marginTop: 14 }}>
          <input type="hidden" name="id" value={id} />
          {p.status !== "open" && <button className="btn" name="status" value="open">Reopen</button>}
          {p.status === "open" && <button className="btn" name="status" value="full">Mark full</button>}
          {p.status !== "cancelled" && <button className="btn" name="status" value="cancelled">Cancel</button>}
        </form>
      )}
    </main>
  );
}

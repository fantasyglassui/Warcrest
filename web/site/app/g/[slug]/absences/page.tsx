import { guildFor } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { addAbsence, removeAbsence } from "../actions";

type Absence = { id: number; character: string; from_date: string; to_date: string; note: string; user_id: string };

export default async function Absences({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string }> }) {
  const { slug } = await params;
  const { ok, error } = await searchParams;
  const { guild, role, user } = await guildFor(slug);
  const today = new Date().toISOString().slice(0, 10);
  const { data } = await admin().from("absences").select("*").eq("guild_id", guild.id).gte("to_date", today).order("from_date");
  const list = (data ?? []) as Absence[];
  return (
    <>
      <div className="head"><div><div className="label">Guild</div><h1>Absences</h1></div><span className="muted small">So officers know who's away before planning raids</span></div>
      {ok && <p className="notice">{ok}</p>}
      {error && <p className="notice error">{error}</p>}
      {role && (
        <div className="card" style={{ marginBottom: 14 }}>
          <h2>I'll be away</h2>
          <form action={addAbsence} className="row">
            <input type="hidden" name="slug" value={slug} />
            <input type="date" name="from" defaultValue={today} required />
            <input type="date" name="to" defaultValue={today} required />
            <input name="note" placeholder="Note (optional)" />
            <button className="btn primary">Save</button>
          </form>
        </div>
      )}
      <div className="card">
        <table><thead><tr><th>Who</th><th>From</th><th>To</th><th>Note</th><th></th></tr></thead><tbody>
          {list.map((a) => (
            <tr key={a.id}><td><b>{a.character}</b></td><td>{a.from_date}</td><td>{a.to_date}</td><td className="muted">{a.note}</td>
              <td className="num">{role && (role !== "member" || a.user_id === user?.id) && (
                <form action={removeAbsence}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={a.id} /><button className="btn small">Remove</button></form>)}</td></tr>
          ))}
        </tbody></table>
        {list.length === 0 && <p className="muted">Nobody's away.</p>}
      </div>
    </>
  );
}

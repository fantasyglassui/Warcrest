import { guildFor, atLeast } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { bankRequest, bankDecide, loanPayment, cancelBankRequest } from "../../../community-actions";

type Req = { id: number; user_id: string | null; character: string; kind: string; item: string; qty: number; gold: number; repaid: number; due: string | null; reason: string; status: string; created_at: string };
const STATUS_PILL: Record<string, string> = { pending: "tentative", approved: "accept", given: "accept", repaid: "accept", declined: "decline" };

export default async function Bank({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string }> }) {
  const { slug } = await params;
  const sp = await searchParams;
  const { guild, role, user } = await guildFor(slug);
  const officer = role ? atLeast(role, "officer") : false;
  const { data } = await admin().from("bank_requests").select("*").eq("guild_id", guild.id).order("created_at", { ascending: false }).limit(200);
  const list = (data ?? []) as Req[];
  const mine = list.filter((r) => r.user_id === user?.id);
  const pending = list.filter((r) => r.status === "pending");
  const loans = list.filter((r) => r.kind === "loan" && (r.status === "given" || r.status === "approved"));
  const owed = loans.reduce((n, r) => n + r.gold - r.repaid, 0);
  const what = (r: Req) => r.kind === "item" ? `${r.qty > 1 ? `${r.qty}× ` : ""}${r.item}` : r.kind === "gold" ? `${r.gold}g` : `${r.gold}g loan${r.due ? ` (back by ${r.due})` : ""}`;
  const today = new Date().toISOString().slice(0, 10);
  return (
    <>
      <div className="head"><div><div className="label">Guild</div><h1>Guild bank</h1></div>{officer && <span className="muted">{owed}g out on loan</span>}</div>
      {sp.ok && <p className="notice">{sp.ok}</p>}
      {sp.error && <p className="notice error">{sp.error}</p>}
      <div className="grid cols-2" style={{ marginBottom: 14 }}>
        {role && (
          <div className="card">
            <h2>Ask the bank</h2>
            <form action={bankRequest} className="list">
              <input type="hidden" name="slug" value={slug} />
              <select name="kind" defaultValue="item"><option value="item">An item</option><option value="gold">Gold</option><option value="loan">A gold loan (paid back)</option></select>
              <div className="row" style={{ display: "flex", gap: 8 }}><input name="item" placeholder="Item (for an item)" /><input type="number" name="qty" defaultValue={1} min={1} max={200} style={{ flex: "0 0 80px" }} title="How many" /></div>
              <div className="row" style={{ display: "flex", gap: 8 }}><input type="number" name="gold" placeholder="Gold" min={0} /><input type="date" name="due" title="Loans: pay back by" /></div>
              <textarea name="reason" rows={2} placeholder="What it's for" />
              <button className="btn primary">Send request</button>
            </form>
          </div>
        )}
        <div className="card">
          <h2>Your requests</h2>
          {mine.length === 0 && <p className="muted small">None yet.</p>}
          <table><tbody>{mine.map((r) => (
            <tr key={r.id}><td>{what(r)}</td><td><span className={`pill ${STATUS_PILL[r.status]}`}>{r.status}</span>{r.kind === "loan" && r.repaid > 0 ? <span className="small muted"> {r.repaid}g paid</span> : null}</td>
              <td className="num">{r.status === "pending" && <form action={cancelBankRequest}><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={r.id} /><button className="btn small">Cancel</button></form>}</td></tr>))}</tbody></table>
        </div>
      </div>
      {officer && (
        <div className="grid cols-2">
          <div className="card">
            <h2>Waiting for an answer ({pending.length})</h2>
            {pending.length === 0 && <p className="muted small">Nothing waiting.</p>}
            {pending.map((r) => (
              <form key={r.id} action={bankDecide} className="row" style={{ borderTop: "1px solid var(--edge)", padding: "8px 0" }}>
                <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={r.id} />
                <span style={{ flex: 1 }}><b>{r.character}</b>: {what(r)}{r.reason && <div className="muted small">{r.reason}</div>}</span>
                <button className="btn small primary" name="status" value={r.kind === "loan" ? "given" : "approved"}>{r.kind === "loan" ? "Lend" : "Approve"}</button>
                <button className="btn small" name="status" value="declined">Decline</button>
              </form>
            ))}
          </div>
          <div className="card">
            <h2>Loans out</h2>
            {loans.length === 0 && <p className="muted small">No gold out on loan.</p>}
            {loans.map((r) => (
              <form key={r.id} action={loanPayment} className="row" style={{ borderTop: "1px solid var(--edge)", padding: "8px 0" }}>
                <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={r.id} />
                <span style={{ flex: 1 }}><b>{r.character}</b> owes <b>{r.gold - r.repaid}g</b> of {r.gold}g{r.due ? <span className={r.due < today ? "bad small" : "muted small"}> · due {r.due}</span> : null}</span>
                <input type="number" name="paid" placeholder="Paid" min={1} style={{ flex: "0 0 90px" }} />
                <button className="btn small">Record</button>
              </form>
            ))}
          </div>
          <div className="card" style={{ gridColumn: "1 / -1" }}>
            <h2>Approved, still to hand over</h2>
            {list.filter((r) => r.status === "approved").map((r) => (
              <form key={r.id} action={bankDecide} className="row"><input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={r.id} />
                <span style={{ flex: 1 }}><b>{r.character}</b>: {what(r)}</span><button className="btn small" name="status" value="given">Mark given</button></form>
            ))}
            {list.filter((r) => r.status === "approved").length === 0 && <p className="muted small">Nothing to hand over.</p>}
          </div>
        </div>
      )}
    </>
  );
}

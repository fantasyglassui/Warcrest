import { guildFor, atLeast } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { characterSlug, blizzardOn } from "@/lib/blizzard";
import { characterProfile } from "@/lib/characters";
import { items as loadItems, searchItems, ep, QUALITY_COLOR } from "@/lib/items";
import { SLOTS, ALL_SPECS, WEIGHT_PRESETS } from "@/lib/loot";
import { saveGearPlan } from "../loot-actions";

const SLOT_OF: Record<string, string> = { HEAD: "Head", NECK: "Neck", SHOULDER: "Shoulder", BACK: "Back", CHEST: "Chest", WRIST: "Wrist", HANDS: "Hands", WAIST: "Waist", LEGS: "Legs", FEET: "Feet", FINGER_1: "Finger 1", FINGER_2: "Finger 2", TRINKET_1: "Trinket 1", TRINKET_2: "Trinket 2", MAIN_HAND: "Main Hand", OFF_HAND: "Off Hand", RANGED: "Ranged" };
const weightsText = (w: Record<string, number>) => Object.entries(w).map(([k, v]) => `${k} = ${v}`).join("\n");

export default async function Gear({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<Record<string, string | undefined>> }) {
  const { slug } = await params;
  const sp = await searchParams;
  const { guild, role, user } = await guildFor(slug);
  const officer = role ? atLeast(role, "officer") : false;
  const db = admin();
  const { data: me } = user ? await db.from("guild_members").select("character").eq("guild_id", guild.id).eq("user_id", user.id).maybeSingle<{ character: string }>() : { data: null };
  const who = (officer && sp.c) || me?.character || "";
  const spec = sp.spec && ALL_SPECS.includes(sp.spec) ? sp.spec : ALL_SPECS[0];
  const { data: plan } = await db.from("gear_plans").select("weights, candidates").eq("guild_id", guild.id).eq("character", who).eq("spec", spec)
    .maybeSingle<{ weights: Record<string, number>; candidates: Record<string, number[]> }>();
  const preset = sp.preset && WEIGHT_PRESETS[sp.preset] ? WEIGHT_PRESETS[sp.preset] : null;
  const weights = preset ?? plan?.weights ?? WEIGHT_PRESETS["Physical (strength)"];
  const cands = plan?.candidates ?? {};
  const prof = who ? await characterProfile(guild.region, characterSlug(who)) : null;
  const wornBySlot = new Map<string, number>();
  const wornName = new Map<string, string>();
  for (const g of prof?.equipment?.equipped_items ?? []) { const s = SLOT_OF[g.slot?.type ?? ""]; if (s && g.item?.id) { wornBySlot.set(s, g.item.id); wornName.set(s, g.name ?? ""); } }
  const all = await loadItems([...Object.values(cands).flat(), ...wornBySlot.values()]);
  const found = sp.find ? await searchItems(sp.find) : [];
  return (
    <>
      <div className="head"><div><div className="label">Raids &amp; loot</div><h1>Gear planner</h1></div></div>
      {sp.ok && <p className="notice">{sp.ok}</p>}
      {sp.error && <p className="notice error">{sp.error}</p>}
      {!blizzardOn() && <p className="notice error">Item stats come from Blizzard's API, which isn't set up on this site.</p>}
      <form className="row card" style={{ marginBottom: 14 }}>
        {officer && <input name="c" defaultValue={who} placeholder="Character" />}
        <select name="spec" defaultValue={spec}>{ALL_SPECS.map((s) => <option key={s}>{s}</option>)}</select>
        <select name="preset" defaultValue=""><option value="">Saved weights</option>{Object.keys(WEIGHT_PRESETS).map((p) => <option key={p}>{p}</option>)}</select>
        <button className="btn">Show</button>
      </form>
      <div className="grid cols-2">
        <div className="card" style={{ padding: 0 }}>
          <h2 style={{ padding: "14px 18px 0" }}>Best per slot <span className="muted small">(EP = stats × weights)</span></h2>
          <table><tbody>{SLOTS.map((s) => {
            const worn = wornBySlot.get(s); const wi = worn ? all.get(worn) : undefined;
            const ranked = (cands[s] ?? []).map((id) => all.get(id)).filter(Boolean).map((it) => ({ it: it!, ep: ep(it!, weights) })).sort((a, b) => b.ep - a.ep);
            const wEp = wi ? ep(wi, weights) : 0;
            return (
              <tr key={s}><td className="muted small" style={{ verticalAlign: "top" }}>{s}</td>
                <td>
                  {!wi && wornName.get(s) && <div className="small"><span className="faint">Worn: </span>{wornName.get(s)} <span className="faint">(Blizzard has no stats for it)</span></div>}
                  {wi && <div className="small"><span className="faint">Worn: </span><span style={{ color: QUALITY_COLOR[wi.quality] }}>{wi.name}</span> <span className="faint">{wEp}</span></div>}
                  {ranked.map(({ it, ep: e }, i) => <div key={it.id} className="small"><span style={{ color: QUALITY_COLOR[it.quality], fontWeight: i === 0 ? 700 : 400 }}>{it.name}</span> <b>{e}</b>{wi ? <span className={e > wEp ? "good" : "bad"}> {e > wEp ? "+" : ""}{Math.round((e - wEp) * 10) / 10}</span> : null}</div>)}
                  {!wi && !wornName.get(s) && !ranked.length && <span className="faint small">–</span>}
                </td></tr>);
          })}</tbody></table>
        </div>
        <div className="list">
          {role && (
            <div className="card">
              <h2>Weights and items to compare</h2>
              <form action={saveGearPlan} className="list">
                <input type="hidden" name="slug" value={slug} /><input type="hidden" name="character" value={who} /><input type="hidden" name="spec" value={spec} />
                <label className="small">Stat weights, one per line (<code>STRENGTH = 2</code>; ARMOR and DPS work too)<textarea name="weights" rows={6} defaultValue={weightsText(weights)} /></label>
                {SLOTS.map((s) => (
                  <label key={s} className="small" style={{ display: "grid", gridTemplateColumns: "90px 1fr", gap: 8, alignItems: "center" }}>
                    <span className="muted">{s}</span><input name={`c_${s}`} defaultValue={(cands[s] ?? []).join(", ")} placeholder="Item ids, like 19137, 16866" />
                  </label>
                ))}
                <button className="btn primary">Save and compare</button>
              </form>
            </div>
          )}
          <div className="card">
            <h2>Find an item's id</h2>
            <form className="row"><input type="hidden" name="spec" value={spec} />{officer && <input type="hidden" name="c" value={who} />}<input name="find" defaultValue={sp.find ?? ""} placeholder="Item name" /><button className="btn">Search</button></form>
            {sp.find && <ul className="small">{found.map((f) => <li key={f.id}><span style={{ color: QUALITY_COLOR[f.quality] }}>{f.name}</span> <code>{f.id}</code></li>)}{found.length === 0 && <li className="muted">Nothing found.</li>}</ul>}
          </div>
        </div>
      </div>
    </>
  );
}

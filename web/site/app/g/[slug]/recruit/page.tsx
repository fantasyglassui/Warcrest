import Link from "next/link";
import { guildFor } from "@/lib/auth";
import { admin } from "@/lib/supabase/admin";
import { className } from "@/lib/format";
import Name from "@/components/Name";
import { saveListing, moveApplication } from "../../../community-actions";

type App = { id: string; character: string; class: string; level: number; spec: string; about: string; experience: string; availability: string; contact: string; stage: string; notes: string; created_at: string };
const STAGES = [["new", "New"], ["talking", "Talking"], ["trial", "Trial"], ["accepted", "Accepted"], ["declined", "Declined"]] as const;
const CLASSES = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"];

export default async function Recruit({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string }> }) {
  const { slug } = await params;
  const sp = await searchParams;
  const { guild } = await guildFor(slug, "officer");
  const { data } = await admin().from("applications").select("*").eq("guild_id", guild.id).order("created_at", { ascending: false }).limit(200);
  const apps = (data ?? []) as App[];
  return (
    <>
      <div className="head"><div><div className="label">Guild</div><h1>Recruiting</h1></div>
        {guild.listed && <Link className="btn small" href={`/finder/${slug}`}>Your public page</Link>}</div>
      {sp.ok && <p className="notice">{sp.ok}</p>}
      {sp.error && <p className="notice error">{sp.error}</p>}
      <div className="kanban" style={{ marginBottom: 16 }}>
        {STAGES.map(([key, label]) => {
          const col = apps.filter((a) => a.stage === key);
          return (
            <div key={key} className="card">
              <div className="label">{label} ({col.length})</div>
              {col.map((a) => {
                const i = STAGES.findIndex((s) => s[0] === key);
                return (
                  <details key={a.id} className="chip" style={{ cursor: "default" }}>
                    <summary><Name name={a.character} cls={a.class} /> <span className="faint small">{a.level} {className(a.class)}</span></summary>
                    <div className="small" style={{ marginTop: 6 }}>
                      {a.spec && <p><b>Spec:</b> {a.spec}</p>}
                      {a.about && <p style={{ whiteSpace: "pre-wrap" }}>{a.about}</p>}
                      {a.experience && <p style={{ whiteSpace: "pre-wrap" }}><b>Experience:</b> {a.experience}</p>}
                      {a.availability && <p><b>Can raid:</b> {a.availability}</p>}
                      {a.contact && <p><b>Contact:</b> {a.contact}</p>}
                      <form action={moveApplication} className="list">
                        <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={a.id} />
                        <textarea name="notes" rows={2} defaultValue={a.notes} placeholder="Officer notes" />
                        <div className="row" style={{ display: "flex", gap: 4, flexWrap: "wrap" }}>
                          {i > 0 && i < 3 && <button className="btn small" name="stage" value={STAGES[i - 1][0]}>‹ {STAGES[i - 1][1]}</button>}
                          <button className="btn small" name="stage" value={key}>Save notes</button>
                          {i < 3 && <button className="btn small primary" name="stage" value={STAGES[i + 1][0]}>{STAGES[i + 1][1]} ›</button>}
                          {key !== "declined" && key !== "accepted" && <button className="btn small" name="stage" value="declined">Decline</button>}
                        </div>
                      </form>
                    </div>
                  </details>
                );
              })}
            </div>
          );
        })}
      </div>
      <div className="card">
        <h2>Guild finder listing</h2>
        <p className="muted small">Listed guilds show on the public guild finder; players apply there with their Discord account. New applications are posted in your Discord channel.</p>
        <form action={saveListing} className="list">
          <input type="hidden" name="slug" value={slug} />
          <label className="small" style={{ display: "flex", gap: 8, alignItems: "center" }}><input type="checkbox" name="listed" defaultChecked={guild.listed} style={{ width: "auto" }} /> Show us on the guild finder</label>
          <div className="row" style={{ display: "flex", gap: 8 }}>
            <select name="faction" defaultValue={guild.faction}><option value="">Faction</option><option>Alliance</option><option>Horde</option></select>
            <input name="language" defaultValue={guild.language} placeholder="Language" />
            <input name="raid_times" defaultValue={guild.raid_times} placeholder="Raid times, like Thu and Sun 8-11 PM ET" />
          </div>
          <textarea name="pitch" rows={4} defaultValue={guild.pitch} placeholder="Tell players about the guild" />
          <input name="discord_invite" defaultValue={guild.discord_invite} placeholder="Discord invite link (https://discord.gg/...)" />
          <div className="label">Classes we want</div>
          <div className="grid cols-3">
            {CLASSES.map((c) => <label key={c} className="small">{className(c)} <select name={`w_${c}`} defaultValue={guild.wanted?.[c] ?? ""}><option value="">Closed</option><option value="low">Low</option><option value="medium">Medium</option><option value="high">High</option></select></label>)}
          </div>
          <button className="btn primary">Save listing</button>
        </form>
      </div>
    </>
  );
}

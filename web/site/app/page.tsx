import Link from "next/link";
import { admin } from "@/lib/supabase/admin";
import { classColor } from "@/lib/format";
import ClassBadge from "@/components/ClassBadge";
import { SiteHeader, SiteFooter, DOWNLOAD_URL, BOT_INVITE_URL } from "@/components/SiteChrome";

const PARTIES: [string, string][][] = [
  [["Bram Ironvale", "WARRIOR"], ["Hesk Duneborn", "WARRIOR"], ["Aldric Brightwell", "PALADIN"], ["Mira Dawnsong", "PRIEST"], ["Tess Quickfen", "ROGUE"]],
  [["Lyra Frostmere", "MAGE"], ["Oren Ashveil", "MAGE"], ["Vex Morrow", "WARLOCK"], ["Fen Oakhart", "DRUID"]],
  [["Kael Swiftbrook", "HUNTER"], ["Rinna Thornfield", "HUNTER"], ["Dax Coldwater", "ROGUE"], ["Senna Vale", "PRIEST"], ["Bryn Mossheart", "DRUID"]],
];
const ROLE_ICON = {
  tank: <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#7ab8ff" strokeWidth="2" aria-hidden="true"><path d="M12 3l7 3v6c0 4-3 7-7 9-4-2-7-5-7-9V6z" /></svg>,
  healer: <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#6fd08c" strokeWidth="2.4" aria-hidden="true"><path d="M12 5v14M5 12h14" /></svg>,
  melee: <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#ff8c6b" strokeWidth="2" aria-hidden="true"><path d="M5 19L19 5M14 5h5v5" /></svg>,
  ranged: <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="#c79cff" strokeWidth="2" aria-hidden="true"><circle cx="12" cy="12" r="7" /><circle cx="12" cy="12" r="2" /></svg>,
};
const FEATURES: [string, string][] = [
  ["Raid schedule", "Weekly raids, resets, several groups a night, and an absence calendar officers can plan around."],
  ["Auto split", "Fills each group to your comp, spreads loot wishes and gives a seat to whoever sat out last time."],
  ["Boss plans", "Tanks, interrupts and positions per boss, with a map, saved as templates for next week."],
  ["Loot", "Soft reserves with weights, loot council votes, BiS lists, RCLootCouncil import and a gear planner."],
  ["Battle.net", "Link your account and you join your guild on your own. Rosters and gear come from the armory."],
  ["Guild bank", "Ask for items, gold or a loan; officers approve and track what's paid back."],
  ["Recruiting", "A guild finder listing, an apply form and a pipeline from first chat to trial."],
  ["PUG raids", "Host an open raid with roles and soft reserves; your guild's Discord gets the post."],
];

export default async function Home({ searchParams }: { searchParams: Promise<{ error?: string }> }) {
  const { error } = await searchParams;
  const { data: demo } = await admin().from("guilds").select("slug").eq("slug", "demo").maybeSingle();
  const demoBtn = demo ? <Link className="btn primary big" href="/g/demo">Try the live demo</Link> : null;
  return (
    <div className="landing">
      <SiteHeader />
      <div className="wrap">
        {error && <p className="notice error" style={{ marginTop: 16 }}>Signing in didn't work. Try again.</p>}
        <section className="hero2">
          <div style={{ flex: "1 1 480px", minWidth: 0 }}>
            <div className="eyebrow">The guild add-on for WoW: Forever</div>
            <h1>Your guild runs in game. Now it runs everywhere.</h1>
            <p className="lead" style={{ maxWidth: 560, margin: "0 0 32px" }}>Raid sign-ups, parties, boss plans and loot on the web and in Discord, fed by the Warcrest add-on: real PvP kills, DKP, guild rep and titles from the game itself.</p>
            <div style={{ display: "flex", gap: 12, flexWrap: "wrap" }}>
              {demoBtn}
              <Link className={`btn big${demo ? "" : " primary"}`} href="/signin">Sign in</Link>
              <a className="btn big" href={DOWNLOAD_URL} target="_blank" rel="noopener noreferrer">Download free</a>
            </div>
            <div className="muted" style={{ display: "flex", gap: 28, marginTop: 36, fontSize: 14, flexWrap: "wrap" }}>
              <span><b style={{ color: "var(--text)", fontSize: 20 }}>315</b> achievements</span>
              <span><b style={{ color: "var(--text)", fontSize: 20 }}>4</b> languages</span>
              <span><b style={{ color: "var(--text)", fontSize: 20 }}>0</b> setup: install and it syncs</span>
            </div>
          </div>
          <div className="card" style={{ flex: "1 1 520px", minWidth: 0, borderRadius: 14, boxShadow: "0 30px 80px rgba(0,0,0,.55)" }}>
            <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", marginBottom: 14 }}>
              <div><h3 style={{ fontSize: 18, margin: 0 }}>Molten Core</h3><div className="faint small">Thursday 8:00 PM · Group A</div></div>
              <span className="pill accept">Sign-ups open</span>
            </div>
            <div style={{ display: "flex", gap: 18, fontSize: 13, marginBottom: 16, flexWrap: "wrap", alignItems: "center" }}>
              <span style={{ display: "flex", gap: 6, alignItems: "center" }}>{ROLE_ICON.tank}<b>4</b><span className="faint">tanks</span></span>
              <span style={{ display: "flex", gap: 6, alignItems: "center" }}>{ROLE_ICON.healer}<b>9</b><span className="faint">healers</span></span>
              <span style={{ display: "flex", gap: 6, alignItems: "center" }}>{ROLE_ICON.melee}<b>12</b><span className="faint">melee</span></span>
              <span style={{ display: "flex", gap: 6, alignItems: "center" }}>{ROLE_ICON.ranged}<b>11</b><span className="faint">ranged</span></span>
              <span className="faint" style={{ marginLeft: "auto" }}>36 / 40</span>
            </div>
            <div className="grid" style={{ gridTemplateColumns: "repeat(3, minmax(0, 1fr))", gap: 10 }}>
              {PARTIES.map((p, i) => (
                <div key={i}>
                  <div className="faint" style={{ fontSize: 11, fontWeight: 700, letterSpacing: ".1em", marginBottom: 6 }}>PARTY {i + 1}</div>
                  <div style={{ display: "flex", flexDirection: "column", gap: 5 }}>
                    {p.map(([n, c]) => <div key={n} className="slot" style={{ color: classColor(c) }}><ClassBadge cls={c} />{n}</div>)}
                    {p.length < 5 && <div className="slot faint" style={{ borderStyle: "dashed", justifyContent: "center", fontWeight: 500 }}>Drop here</div>}
                  </div>
                </div>
              ))}
            </div>
            <div className="faint small" style={{ marginTop: 12 }}>Drag players between parties. Sign-ups from the site, Discord and the game land here.</div>
          </div>
        </section>
      </div>

      <section id="features" className="band">
        <div className="wrap sec" style={{ display: "flex", flexWrap: "wrap", gap: 56, alignItems: "center" }}>
          <div style={{ flex: "1 1 420px", minWidth: 0 }}>
            <div className="eyebrow">Discord</div>
            <h2>Sign up without leaving Discord.</h2>
            <p className="lead" style={{ margin: "0 0 18px" }}>Every raid you plan is posted in your channel with buttons for tank, healer, melee and ranged, bench, tentative and absent. The post updates itself as people sign up, and the bot pings everyone coming before the pull.</p>
            <p className="faint" style={{ margin: "0 0 22px" }}>Also: /next, /away, /loot, /reserves, /dkp, /armory and /pvp from any channel, applications and absences in your officer channel, and a recap every Monday.</p>
            <a className="btn primary" href={BOT_INVITE_URL} target="_blank" rel="noopener noreferrer">Add Warcrest to Discord</a>
            <p className="faint small" style={{ margin: "10px 0 0" }}>Then type <code>/warcrest link</code> and your guild&apos;s join code (from Settings on the site) in your raid channel.</p>
          </div>
          <div style={{ flex: "1 1 480px", minWidth: 0, background: "#313338", borderRadius: 10, padding: "18px 20px" }}>
            <div style={{ display: "flex", gap: 12, alignItems: "flex-start" }}>
              <div className="crestbox" style={{ width: 40, height: 40, borderRadius: "50%", fontSize: 18 }}>W</div>
              <div style={{ flex: 1, minWidth: 0 }}>
                <div style={{ display: "flex", gap: 8, alignItems: "center" }}><b>Warcrest</b><span style={{ background: "#5865f2", color: "#fff", fontSize: 10, fontWeight: 700, padding: "1px 5px", borderRadius: 3 }}>APP</span><span style={{ color: "#949ba4", fontSize: 12 }}>Today at 6:02 PM</span></div>
                <div style={{ marginTop: 8, background: "#2b2d31", borderLeft: "4px solid #e0b94c", borderRadius: 4, padding: "12px 14px" }}>
                  <div style={{ color: "#00a8fc", fontWeight: 700 }}>Molten Core · Group A</div>
                  <div style={{ color: "#dbdee1", fontSize: 14, margin: "6px 0 10px" }}>Thursday, December 10 at 8:00 PM (in 2 days)<br />36/40 signed up · Sign-ups open</div>
                  <div className="grid" style={{ gridTemplateColumns: "repeat(2, minmax(0, 1fr))", gap: "8px 16px", fontSize: 13, color: "#dbdee1" }}>
                    <div><b style={{ color: "#f2f4f8" }}>Tanks (4)</b><br />Bram, Hesk, Aldric, Torv</div>
                    <div><b style={{ color: "#f2f4f8" }}>Healers (9)</b><br />Mira, Senna, Fen, Ilsa +5</div>
                    <div><b style={{ color: "#f2f4f8" }}>Melee (12)</b><br />Tess, Dax, Rook, Ves +8</div>
                    <div><b style={{ color: "#f2f4f8" }}>Ranged (11)</b><br />Lyra, Oren, Vex, Kael +7</div>
                  </div>
                </div>
                <div style={{ display: "flex", gap: 8, marginTop: 10, flexWrap: "wrap" }}>
                  {["Tank", "Healer", "Melee", "Ranged"].map((b) => <span key={b} style={{ background: "#248046", color: "#fff", fontSize: 13, fontWeight: 600, padding: "6px 12px", borderRadius: 4 }}>{b}</span>)}
                  <span style={{ background: "#4e5058", color: "#fff", fontSize: 13, fontWeight: 600, padding: "6px 12px", borderRadius: 4 }}>Bench</span>
                  <span style={{ background: "#da373c", color: "#fff", fontSize: 13, fontWeight: 600, padding: "6px 12px", borderRadius: 4 }}>Absent</span>
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>

      <section className="wrap sec">
        <div style={{ maxWidth: 720, marginBottom: 40 }}>
          <div className="eyebrow">Only Warcrest has this</div>
          <h2>Straight from the game, not typed in by an officer.</h2>
          <p className="lead" style={{ margin: 0 }}>The add-on records what happens in game and shares it with every guildmate who has it. The website shows it all.</p>
        </div>
        <div className="grid cols-3" style={{ gap: 18 }}>
          <div className="card">
            <h3 style={{ fontSize: 20 }}>PvP kills</h3>
            <div className="faint small" style={{ marginBottom: 16 }}>Who got the killing blow, where, and on whom</div>
            {[["Dax", "ROGUE", "Grukk", "Stranglethorn"], ["Lyra", "MAGE", "Zal'jin", "Tarren Mill"], ["Bram", "WARRIOR", "Morka", "Blackrock"]].map(([a, c, v, z]) => (
              <div key={a} className="li"><span style={{ color: classColor(c), fontWeight: 600 }}>{a}</span><span className="faint">killed</span><span className="bad">{v}</span><span className="faint" style={{ marginLeft: "auto" }}>{z}</span></div>))}
          </div>
          <div className="card">
            <h3 style={{ fontSize: 20 }}>DKP</h3>
            <div className="faint small" style={{ marginBottom: 16 }}>Standings shared between mains and alts</div>
            {[["Mira Dawnsong", "PRIEST", 412], ["Bram Ironvale", "WARRIOR", 388], ["Vex Morrow", "WARLOCK", 351]].map(([n, c, d], i) => (
              <div key={n as string} className="li"><span className="faint" style={{ width: 18 }}>{i + 1}</span><span style={{ color: classColor(c as string), fontWeight: 600 }}>{n}</span><b style={{ marginLeft: "auto" }}>{d}</b></div>))}
          </div>
          <div className="card">
            <h3 style={{ fontSize: 20 }}>Guild rep and titles</h3>
            <div className="faint small" style={{ marginBottom: 16 }}>Earned by playing, shown in chat</div>
            <div className="li"><span style={{ color: classColor("DRUID"), fontWeight: 600 }}>Fen Oakhart</span><span style={{ color: "#ff8c3a", marginLeft: "auto" }}>Exalted</span></div>
            <div className="li"><span style={{ color: classColor("HUNTER"), fontWeight: 600 }}>Kael</span><span className="muted">the Unbreakable</span><span className="faint" style={{ marginLeft: "auto" }}>new title</span></div>
            <div className="li"><span style={{ color: classColor("PALADIN"), fontWeight: 600 }}>Aldric</span><span className="muted">Really Did</span><span className="faint" style={{ marginLeft: "auto" }}>level 60</span></div>
          </div>
        </div>
      </section>

      <section className="band">
        <div className="wrap sec">
          <div className="eyebrow">Everything else your guild needs</div>
          <h2 style={{ maxWidth: 760, marginBottom: 36 }}>One place for raid night, loot and the guild.</h2>
          <div className="feat">
            {FEATURES.map(([t, d]) => <div key={t} className="card"><h3 style={{ fontSize: 17 }}>{t}</h3><div className="muted small" style={{ lineHeight: 1.5 }}>{d}</div></div>)}
          </div>
        </div>
      </section>

      <section className="wrap sec" style={{ textAlign: "center" }}>
        <h2 style={{ fontSize: 44 }}>{demo ? "See it with a real guild's raid week." : "Bring your guild along."}</h2>
        <p className="lead" style={{ margin: "0 auto 30px", maxWidth: 620 }}>{demo ? "The demo guild is full of raids, sign-ups, loot and PvP. Click around; nothing you do changes anything." : "Sign in, add your guild, and everyone who links Battle.net joins on their own."}</p>
        <div style={{ display: "flex", gap: 12, justifyContent: "center", flexWrap: "wrap" }}>
          {demoBtn}
          <Link className={`btn big${demo ? "" : " primary"}`} href="/signin">Sign in</Link>
        </div>
      </section>
      <SiteFooter />
    </div>
  );
}

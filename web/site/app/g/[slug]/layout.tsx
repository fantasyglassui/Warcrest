import NavLink from "@/components/NavLink";
import { guildFor, atLeast } from "@/lib/auth";

export default async function GuildLayout({ children, params }: { children: React.ReactNode; params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { guild, role } = await guildFor(slug);
  const base = `/g/${guild.slug}`;
  return (
    <div className="shell">
      <aside className="side">
        <div className="brand">
          <div className="crest">{guild.name.charAt(0)}</div>
          <div><b>{guild.name}</b><span>Warcrest</span></div>
        </div>
        <nav className="nav">
          <NavLink href={base} exact>Overview</NavLink>
          <div className="group label">Guild</div>
          <NavLink href={`${base}/roster`}>Roster</NavLink>
          <NavLink href={`${base}/events`}>Events</NavLink>
          <NavLink href={`${base}/absences`}>Absences</NavLink>
          <NavLink href={`${base}/bank`}>Guild bank</NavLink>
          {role && atLeast(role, "officer") && <NavLink href={`${base}/recruit`}>Recruiting</NavLink>}
          <div className="group label">Raids &amp; loot</div>
          <NavLink href={`${base}/schedule`}>Raid schedule</NavLink>
          {role && atLeast(role, "officer") && <NavLink href={`${base}/split`}>Auto split</NavLink>}
          {role && atLeast(role, "officer") && <NavLink href={`${base}/comps`}>Raid templates</NavLink>}
          <NavLink href={`${base}/raids`}>In-game raids</NavLink>
          <NavLink href={`${base}/loot`}>Loot history</NavLink>
          <NavLink href={`${base}/bis`}>BiS lists</NavLink>
          <NavLink href={`${base}/gear`}>Gear planner</NavLink>
          <NavLink href={`${base}/dkp`}>DKP</NavLink>
          <div className="group label">PvP &amp; glory</div>
          <NavLink href={`${base}/pvp`}>PvP</NavLink>
          <NavLink href={`${base}/achievements`}>Rep &amp; titles</NavLink>
          <div className="group label">Data</div>
          <NavLink href={`${base}/upload`}>Upload</NavLink>
          {role && atLeast(role, "officer") && <NavLink href={`${base}/settings`}>Settings</NavLink>}
          <NavLink href="/me" exact>Your characters</NavLink>
          <NavLink href="/pugs">PUG raids</NavLink>
          <NavLink href="/finder">Guild finder</NavLink>
          <NavLink href="/guilds" exact>All guilds</NavLink>
        </nav>
        <div className="foot">{role ? `You: ${role}` : "Public page"}</div>
      </aside>
      <main className="main">{children}</main>
    </div>
  );
}

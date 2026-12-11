import Link from "next/link";
import { guildFor, atLeast } from "@/lib/auth";
import { SECTIONS } from "@/components/GuildNav";

// On a phone, the "More" tab: every page of the guild.
export default async function More({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params;
  const { role } = await guildFor(slug);
  const officer = role ? atLeast(role, "officer") : false;
  const base = `/g/${slug}`;
  return (
    <>
      <h1>All pages</h1>
      <div className="list" style={{ gap: 18 }}>
        {SECTIONS.filter((s) => s.key !== "home" && (!s.officer || officer)).map((s) => {
          const items = s.key === "pvp" ? [{ href: "pvp", label: "PvP" }] : s.items.filter((i) => !i.officer || officer);
          return (
            <section key={s.key} className="card" style={{ padding: "8px 16px" }}>
              <div className="label" style={{ padding: "8px 0 4px" }}>{s.label}</div>
              {items.map((i) => <Link key={i.href} href={`${base}/${i.href}`} className="wk" style={{ color: "var(--text)", fontWeight: 600 }}>{i.label}</Link>)}
            </section>
          );
        })}
        <section className="card" style={{ padding: "8px 16px" }}>
          <Link href="/me" className="wk" style={{ color: "var(--text)", fontWeight: 600 }}>Your characters</Link>
          <Link href="/my-guilds" className="wk" style={{ color: "var(--text)", fontWeight: 600 }}>Your guilds</Link>
        </section>
      </div>
    </>
  );
}

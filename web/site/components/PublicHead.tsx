import Link from "next/link";

export default function PublicHead({ label, title, children }: { label?: string; title: string; children?: React.ReactNode }) {
  return (
    <>
      <nav className="row" style={{ display: "flex", gap: 14, marginBottom: 18, alignItems: "center" }}>
        <Link href="/" style={{ fontWeight: 700, letterSpacing: ".08em" }}>WARCREST</Link>
        <Link href="/finder" className="muted">Guild finder</Link>
        <Link href="/pugs" className="muted">PUG raids</Link>
        <Link href="/guilds" className="muted">Your guilds</Link>
      </nav>
      <div className="head"><div>{label && <div className="label">{label}</div>}<h1>{title}</h1></div>{children}</div>
    </>
  );
}

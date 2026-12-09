"use client";
import { useMemo, useState } from "react";

type P = { character: string; role: "tank" | "healer" | "melee" | "ranged"; class: string };
type Layout = { groups: string[][]; bench: string[] };
const COLORS: Record<string, string> = {
  WARRIOR: "#C69B6D", PALADIN: "#F48CBA", HUNTER: "#AAD372", ROGUE: "#FFF468", PRIEST: "#FFFFFF",
  SHAMAN: "#0070DD", MAGE: "#3FC7EB", WARLOCK: "#8788EE", DRUID: "#FF7C0A",
};
const ICON = { tank: "🛡", healer: "✚", melee: "⚔", ranged: "➶" };

// Drag players into parties (or tap one, then tap a party). Officers save; everyone sees.
export default function GroupBoard({ players, initial, size, canEdit, action, slug, raidId }: {
  players: P[]; initial: Layout; size: number; canEdit: boolean; action: (f: FormData) => void; slug: string; raidId: string;
}) {
  const nGroups = Math.max(1, Math.ceil(size / 5));
  const byName = useMemo(() => new Map(players.map((p) => [p.character, p])), [players]);
  const start = (): Layout => {
    const groups = Array.from({ length: nGroups }, (_, i) => (initial.groups[i] ?? []).filter((n) => byName.has(n)));
    const placed = new Set(groups.flat());
    const bench = [...(initial.bench ?? []).filter((n) => byName.has(n) && !placed.has(n))];
    for (const p of players) if (!placed.has(p.character) && !bench.includes(p.character)) bench.push(p.character);
    return { groups, bench };
  };
  const [layout, setLayout] = useState<Layout>(start);
  const [picked, setPicked] = useState<string | null>(null);

  const move = (name: string, to: number | "bench") => {
    setLayout((l) => {
      const groups = l.groups.map((g) => g.filter((n) => n !== name));
      const bench = l.bench.filter((n) => n !== name);
      if (to === "bench") bench.push(name);
      else if (groups[to].length < 5) groups[to].push(name);
      else return l;
      return { groups, bench };
    });
    setPicked(null);
  };

  // Tanks and healers spread first, then everyone else, five to a party.
  const autoFill = () => {
    const groups: string[][] = Array.from({ length: nGroups }, () => []);
    const order = (["tank", "healer", "melee", "ranged"] as const).flatMap((r) => players.filter((p) => p.role === r).map((p) => p.character));
    let g = 0;
    const bench: string[] = [];
    for (const n of order) {
      let tries = 0;
      while (groups[g].length >= 5 && tries < nGroups) { g = (g + 1) % nGroups; tries++; }
      if (groups[g].length >= 5) { bench.push(n); continue; }
      groups[g].push(n);
      g = (g + 1) % nGroups;
    }
    setLayout({ groups, bench });
  };

  const chip = (n: string) => {
    const p = byName.get(n)!;
    return (
      <div key={n} draggable={canEdit} onDragStart={(e) => e.dataTransfer.setData("text/plain", n)}
        onClick={() => canEdit && setPicked(picked === n ? null : n)}
        className="chip" style={{ borderLeftColor: COLORS[p.class] ?? "#c9cfda", outline: picked === n ? "2px solid var(--accent)" : undefined }}>
        <span style={{ color: COLORS[p.class] ?? "inherit", fontWeight: 600 }}>{n}</span> <span className="faint">{ICON[p.role]}</span>
      </div>
    );
  };
  const zone = (to: number | "bench", children: React.ReactNode, title: string, extra?: string) => (
    <div className={`card zone${picked ? " target" : ""}`}
      onDragOver={(e) => canEdit && e.preventDefault()} onDrop={(e) => { e.preventDefault(); move(e.dataTransfer.getData("text/plain"), to); }}
      onClick={(e) => { if (picked && e.target === e.currentTarget) move(picked, to); }}>
      <div className="label" onClick={() => picked && move(picked, to)}>{title} {extra && <span className="faint">{extra}</span>}</div>
      {children}
    </div>
  );
  const counts = (names: string[]) => {
    const c = { tank: 0, healer: 0, melee: 0, ranged: 0 };
    for (const n of names) c[byName.get(n)!.role]++;
    return `${c.tank}/${c.healer}/${c.melee}/${c.ranged}`;
  };
  return (
    <>
      {canEdit && (
        <form action={action} className="row" style={{ marginBottom: 12 }}>
          <input type="hidden" name="slug" value={slug} /><input type="hidden" name="id" value={raidId} />
          <input type="hidden" name="layout" value={JSON.stringify(layout)} />
          <button type="button" className="btn" onClick={autoFill}>Fill parties for me</button>
          <button type="button" className="btn" onClick={() => setLayout({ groups: layout.groups.map(() => []), bench: players.map((p) => p.character) })}>Clear</button>
          <button className="btn primary">Save parties</button>
          <span className="muted small">{picked ? `Tap a party to move ${picked}.` : "Drag names, or tap a name and then a party."}</span>
        </form>
      )}
      <div className="grid cols-4">
        {layout.groups.map((g, i) => zone(i, g.map(chip), `Party ${i + 1}`, `${g.length}/5 · ${counts(g)}`))}
      </div>
      <div style={{ marginTop: 12 }}>{zone("bench", <div className="chips">{layout.bench.map(chip)}</div>, "Not in a party", `${layout.bench.length}`)}</div>
    </>
  );
}

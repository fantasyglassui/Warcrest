export type PlanRow = { label: string; players: string[] };

// "Main tank: Bob, Ann" per line -> [{label, players}]
export function parseRows(src: string): PlanRow[] {
  return src.split(/\r?\n/).map((l) => l.trim()).filter(Boolean).slice(0, 40).map((l) => {
    const i = l.indexOf(":");
    const label = (i >= 0 ? l.slice(0, i) : l).trim().slice(0, 60);
    const players = i >= 0 ? l.slice(i + 1).split(/[,;]/).map((p) => p.trim()).filter(Boolean).slice(0, 20).map((p) => p.slice(0, 40)) : [];
    return { label, players };
  });
}


export const rowsToText = (rows: PlanRow[]) => rows.map((r) => (r.players.length ? `${r.label}: ${r.players.join(", ")}` : r.label)).join("\n");

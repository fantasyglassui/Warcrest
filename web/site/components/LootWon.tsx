import { itemUrl } from "@/lib/format";
import type { WonRow } from "@/lib/lootWon";

// "Loot won" on a character's page: newest first, with icons.
export default function LootWon({ rows, icons, timezone }: { rows: WonRow[]; icons: Map<number, string>; timezone?: string }) {
  return (
    <div className="card" style={{ marginTop: 14 }}>
      <h2>Loot won {rows.length ? <span className="muted small">({rows.length})</span> : null}</h2>
      {rows.length === 0 && <p className="muted small">Nothing recorded yet. Items won in the guild's raids show up here once someone uploads a /wc export.</p>}
      {rows.length > 0 && (
        <table>
          <tbody>{rows.slice(0, 60).map((r, i) => {
            const icon = r.itemId ? icons.get(r.itemId) : undefined;
            return (
              <tr key={i}>
                <td style={{ width: 30 }}>{icon ? <span className="loot-icon" style={{ backgroundImage: `url(${icon})` }} /> : null}</td>
                <td>{r.itemId ? <a href={itemUrl(r.itemId)} target="_blank" rel="noopener noreferrer">{r.item}</a> : r.item}
                  {r.where ? <div className="faint small">{r.where}</div> : null}</td>
                <td className="small">{r.how}{r.source === "rclc" ? <span className="faint"> · RCLC</span> : null}</td>
                <td className="muted small num">{new Date(r.at).toLocaleDateString("en-US", { month: "short", day: "numeric", year: "2-digit", timeZone: timezone || "America/New_York" })}</td>
              </tr>
            );
          })}</tbody>
        </table>
      )}
    </div>
  );
}

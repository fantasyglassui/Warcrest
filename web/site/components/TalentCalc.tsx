"use client";
import { useMemo, useState } from "react";
import type { TalentLayout } from "@/lib/exportCode";
import { place, change, canAdd, spent, treeSpent, encodeRanks, levelFor, MAX_POINTS, type Ranks } from "@/lib/talentRules";

const CELL = 58;

// The talent calculator: three trees from the game's own layout. Click to add a
// point, right-click (or Shift-click) to take one away. readOnly shows a build.
export default function TalentCalc({ layout, icons, initial, readOnly, title }: {
  layout: TalentLayout; icons: Record<number, string>; initial?: Ranks; readOnly?: boolean; title?: string;
}) {
  const { trees, byId } = useMemo(() => place(layout), [layout]);
  const [ranks, setRanks] = useState<Ranks>(initial ?? {});
  const [copied, setCopied] = useState(false);
  const total = spent(ranks);

  function click(id: number, e: React.MouseEvent) {
    e.preventDefault();
    if (readOnly) return;
    const down = e.type === "contextmenu" || e.shiftKey;
    setRanks((r) => change(r, byId, id, down ? -1 : 1));
    setCopied(false);
  }

  function share() {
    const url = new URL(window.location.href);
    url.searchParams.set("b", encodeRanks(ranks));
    window.history.replaceState(null, "", url.toString());
    navigator.clipboard?.writeText(url.toString()).then(() => setCopied(true), () => setCopied(false));
  }

  return (
    <div className="tc">
      <div className="tc-head">
        <div>
          {title ? <b>{title}</b> : null}
          <span className="muted"> {trees.map((t, i) => `${t.name} ${treeSpent(ranks, byId, i + 1)}`).join(" / ")}</span>
        </div>
        <div className="row" style={{ display: "flex", gap: 8, alignItems: "center" }}>
          <span className={total > MAX_POINTS ? "bad" : "muted"}>{total} / {MAX_POINTS} points · level {levelFor(total)}</span>
          {!readOnly && <button className="btn small" onClick={() => { setRanks({}); setCopied(false); }}>Reset</button>}
          {!readOnly && <button className="btn small primary" onClick={share}>{copied ? "Link copied" : "Copy link"}</button>}
        </div>
      </div>
      <div className="tc-trees">
        {trees.map((t, ti) => (
          <div key={ti} className="tc-tree">
            <div className="label">{t.name} <span className="faint">{treeSpent(ranks, byId, ti + 1)}</span></div>
            <div className="tc-grid" style={{ width: t.cols * CELL, height: t.rows * CELL }}>
              {t.nodes.flatMap((n) => n.to.map((to) => {
                const target = byId.get(to);
                if (!target || target.tree !== n.tree) return null;
                const x1 = n.col * CELL + CELL / 2, y1 = n.row * CELL + CELL / 2, x2 = target.col * CELL + CELL / 2, y2 = target.row * CELL + CELL / 2;
                const on = (ranks[n.id] ?? 0) >= n.max;
                return <svg key={`${n.id}-${to}`} className="tc-arrow" width={t.cols * CELL} height={t.rows * CELL}><line x1={x1} y1={y1} x2={x2} y2={y2} className={on ? "on" : ""} /></svg>;
              }))}
              {t.nodes.map((n) => {
                const r = ranks[n.id] ?? 0;
                const open = r > 0 || canAdd(ranks, byId, n.id);
                const icon = n.spell ? icons[n.spell] : undefined;
                return (
                  <button key={n.id} type="button" className={`tc-node${r > 0 ? " on" : ""}${r >= n.max ? " max" : ""}${open ? "" : " locked"}`}
                    style={{ left: n.col * CELL + 7, top: n.row * CELL + 7, backgroundImage: icon ? `url(${icon})` : undefined }}
                    onClick={(e) => click(n.id, e)} onContextMenu={(e) => click(n.id, e)} aria-label={`${n.name} ${r} of ${n.max}`}>
                    {!icon && <span className="tc-letter">{n.name.charAt(0)}</span>}
                    <span className="tc-rank">{r}/{n.max}</span>
                    <span className="tc-tip"><b>{n.name}</b><span className="muted small"> Rank {r}/{n.max}</span>{n.desc ? <span className="small">{n.desc}</span> : null}
                      {n.from.length ? <span className="faint small">Needs {n.from.map((f) => byId.get(f)?.name).join(", ")} at full rank.</span> : null}
                      {n.row > 0 ? <span className="faint small">Needs {n.row * 5} points in {t.name}.</span> : null}</span>
                  </button>
                );
              })}
            </div>
          </div>
        ))}
      </div>
      {!readOnly && <p className="faint small">Click a talent to add a point; right-click or Shift-click to take one away.</p>}
    </div>
  );
}

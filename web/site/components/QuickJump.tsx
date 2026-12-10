"use client";
import { useEffect, useMemo, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { SECTIONS } from "./GuildNav";

type Hit = { label: string; hint: string; href: string };

// Ctrl+K (or / or the Search button): type a page, a raid or a guildmate, Enter to go.
export default function QuickJump({ base, officer, raids, people }: {
  base: string; officer: boolean; raids: { id: string; title: string; split?: string; starts_at: string }[]; people: string[];
}) {
  const router = useRouter();
  const [open, setOpen] = useState(false);
  const [q, setQ] = useState("");
  const [sel, setSel] = useState(0);
  const input = useRef<HTMLInputElement>(null);

  const all = useMemo<Hit[]>(() => {
    const pages: Hit[] = [{ label: "Home", hint: "Page", href: base }, { label: "PvP", hint: "Page", href: `${base}/pvp` }];
    for (const s of SECTIONS) {
      if (s.officer && !officer) continue;
      for (const i of s.items) if (!i.officer || officer) pages.push({ label: i.label, hint: s.label, href: `${base}/${i.href}` });
    }
    const when = (iso: string) => new Date(iso).toLocaleString("en-US", { weekday: "short", month: "short", day: "numeric", hour: "numeric", minute: "2-digit" });
    return [
      ...pages,
      ...raids.map((r) => ({ label: r.split ? `${r.title} · ${r.split}` : r.title, hint: `Raid · ${when(r.starts_at)}`, href: `${base}/r/${r.id}` })),
      ...people.map((p) => ({ label: p, hint: "Character", href: `${base}/c/${encodeURIComponent(p.toLowerCase().replace(/\s+/g, "-"))}` })),
    ];
  }, [base, officer, raids, people]);

  const hits = useMemo(() => {
    const t = q.trim().toLowerCase();
    if (!t) return all.slice(0, 12);
    const score = (h: Hit) => { const l = h.label.toLowerCase(); return l.startsWith(t) ? 0 : l.includes(t) ? 1 : h.hint.toLowerCase().includes(t) ? 2 : 9; };
    return all.map((h) => [score(h), h] as const).filter(([s]) => s < 9).sort((a, b) => a[0] - b[0]).slice(0, 12).map(([, h]) => h);
  }, [q, all]);

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const typing = (e.target as HTMLElement)?.closest?.("input, textarea, select, [contenteditable]");
      if ((e.key === "k" && (e.ctrlKey || e.metaKey)) || (e.key === "/" && !typing)) { e.preventDefault(); setOpen(true); }
      else if (e.key === "Escape") setOpen(false);
    };
    const onOpen = () => setOpen(true);
    window.addEventListener("keydown", onKey);
    window.addEventListener("warcrest:jump", onOpen);
    return () => { window.removeEventListener("keydown", onKey); window.removeEventListener("warcrest:jump", onOpen); };
  }, []);
  useEffect(() => { if (open) { setQ(""); setSel(0); setTimeout(() => input.current?.focus(), 0); } }, [open]);
  useEffect(() => setSel(0), [q]);

  const go = (h?: Hit) => { if (!h) return; setOpen(false); router.push(h.href); };
  if (!open) return null;
  return (
    <div className="qj-back qj-open" onClick={() => setOpen(false)}>
      <div className="qj" role="dialog" aria-label="Jump to" onClick={(e) => e.stopPropagation()}>
        <input ref={input} value={q} onChange={(e) => setQ(e.target.value)} placeholder="Jump to a page, raid or character…"
          onKeyDown={(e) => {
            if (e.key === "ArrowDown") { e.preventDefault(); setSel((s) => Math.min(s + 1, hits.length - 1)); }
            else if (e.key === "ArrowUp") { e.preventDefault(); setSel((s) => Math.max(s - 1, 0)); }
            else if (e.key === "Enter") go(hits[sel]);
          }} />
        <ul>
          {hits.map((h, i) => (
            <li key={h.href + h.label} className={i === sel ? "on" : ""} onMouseEnter={() => setSel(i)} onClick={() => go(h)}>
              <span>{h.label}</span><span className="faint small">{h.hint}</span>
            </li>
          ))}
          {hits.length === 0 && <li className="muted small">Nothing like that.</li>}
        </ul>
        <div className="faint small qj-foot">↑ ↓ to choose · Enter to go · Esc to close</div>
      </div>
    </div>
  );
}

// The button in the top bar.
export function JumpButton() {
  return (
    <button type="button" className="btn qj-btn" onClick={() => window.dispatchEvent(new Event("warcrest:jump"))} title="Jump to a page, raid or character (Ctrl+K)">
      <svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true"><circle cx="11" cy="11" r="7" /><path d="M20 20l-3.5-3.5" /></svg>
      <span className="qj-label">Search</span><kbd>Ctrl K</kbd>
    </button>
  );
}

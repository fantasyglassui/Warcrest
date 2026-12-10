"use client";
import { useEffect } from "react";

// On phones, tables with column headings turn into one card per row (CSS
// .auto-cards below 640px): this labels each cell with its column's heading.
function label(root: ParentNode) {
  root.querySelectorAll?.("table:not(.no-cards)").forEach((t) => {
    const heads = [...t.querySelectorAll(":scope > thead th")].map((th) => (th.textContent || "").trim());
    if (heads.length < 4) return; // up to three columns fit a phone as they are
    t.classList.add("auto-cards");
    t.querySelectorAll(":scope > tbody > tr").forEach((tr) => {
      [...tr.children].forEach((td, i) => {
        if (heads[i] && !td.hasAttribute("data-label")) td.setAttribute("data-label", heads[i]);
      });
    });
  });
}

export default function TableCards() {
  useEffect(() => {
    label(document);
    let queued = false;
    const obs = new MutationObserver(() => {
      if (queued) return;
      queued = true;
      requestAnimationFrame(() => { queued = false; label(document); });
    });
    obs.observe(document.body, { childList: true, subtree: true });
    return () => obs.disconnect();
  }, []);
  return null;
}

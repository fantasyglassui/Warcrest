"use client";
import { useEffect, useState } from "react";
import { usePathname, useRouter, useSearchParams } from "next/navigation";

// Makes saving feel like an app, on every page, without touching each form:
// - the button you clicked shows it's working,
// - the page stays where you were scrolled,
// - "Saved" (or what went wrong) pops up in the corner, and the ?ok= / ?error=
//   the server sent back is taken out of the address.
const KEY = "warcrest:scroll";

export default function FormFeel() {
  const router = useRouter();
  const pathname = usePathname();
  const params = useSearchParams();
  const [toast, setToast] = useState<{ kind: "ok" | "error"; text: string; id: number } | null>(null);

  useEffect(() => {
    const onSubmit = (e: SubmitEvent) => {
      const btn = (e.submitter as HTMLButtonElement | null) ?? (e.target as HTMLFormElement).querySelector("button");
      btn?.classList.add("busy");
      btn?.setAttribute("aria-busy", "true");
      try { sessionStorage.setItem(KEY, JSON.stringify({ path: location.pathname, y: window.scrollY, at: Date.now() })); } catch { /* private mode */ }
    };
    document.addEventListener("submit", onSubmit, true);
    return () => document.removeEventListener("submit", onSubmit, true);
  }, []);

  useEffect(() => {
    // A page arrived: nothing is busy any more.
    document.querySelectorAll("button.busy").forEach((b) => { b.classList.remove("busy"); b.removeAttribute("aria-busy"); });
    const ok = params.get("ok"), error = params.get("error");
    let saved: { path: string; y: number; at: number } | null = null;
    try { saved = JSON.parse(sessionStorage.getItem(KEY) || "null"); } catch { /* none */ }
    if (saved && saved.path === pathname && Date.now() - saved.at < 30_000) {
      sessionStorage.removeItem(KEY);
      requestAnimationFrame(() => window.scrollTo({ top: saved!.y }));
    }
    if (!ok && !error) return;
    setToast({ kind: error ? "error" : "ok", text: error || ok || "", id: Date.now() });
    const rest = new URLSearchParams(params.toString());
    rest.delete("ok"); rest.delete("error");
    const q = rest.toString();
    router.replace(`${pathname}${q ? `?${q}` : ""}${location.hash}`, { scroll: false });
  }, [pathname, params, router]);

  useEffect(() => {
    if (!toast) return;
    const t = setTimeout(() => setToast(null), toast.kind === "error" ? 9000 : 4000);
    return () => clearTimeout(t);
  }, [toast]);

  if (!toast) return null;
  return (
    <div className={`toast ${toast.kind}`} role="status" aria-live="polite" onClick={() => setToast(null)} key={toast.id}>
      <span>{toast.kind === "ok" ? "✓" : "!"}</span>{toast.text}
    </div>
  );
}

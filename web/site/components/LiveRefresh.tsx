"use client";
import { useEffect } from "react";
import { usePathname, useRouter } from "next/navigation";

// Pages that change while you look at them (sign-ups, the roster, the bank, loot)
// fetch themselves again now and then, and when you come back to the tab, so
// you see what others did without reloading. Never while you're typing.
const LIVE = /^\/g\/[^/]+\/(r\/|raids|roster|bank|dkp|loot|events|absences|split|comps|schedule)|^\/g\/[^/]+\/?$/;
const EVERY = 20_000;

function busy() {
  const a = document.activeElement as HTMLElement | null;
  if (a && (a.tagName === "INPUT" || a.tagName === "TEXTAREA" || a.tagName === "SELECT" || a.isContentEditable)) return true;
  return Boolean(document.querySelector("button.busy, dialog[open], .qj-open"));
}

export default function LiveRefresh() {
  const router = useRouter();
  const pathname = usePathname();
  useEffect(() => {
    if (!LIVE.test(pathname)) return;
    let last = Date.now();
    const tick = () => {
      if (document.visibilityState !== "visible" || busy()) return;
      last = Date.now();
      router.refresh();
    };
    const timer = setInterval(tick, EVERY);
    const onShow = () => { if (document.visibilityState === "visible" && Date.now() - last > 5000) tick(); };
    document.addEventListener("visibilitychange", onShow);
    window.addEventListener("focus", onShow);
    return () => { clearInterval(timer); document.removeEventListener("visibilitychange", onShow); window.removeEventListener("focus", onShow); };
  }, [pathname, router]);
  return null;
}

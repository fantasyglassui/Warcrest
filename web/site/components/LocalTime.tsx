"use client";
// A time in the reader's own time zone.
export default function LocalTime({ iso }: { iso: string }) {
  const d = new Date(iso);
  return <time dateTime={iso} suppressHydrationWarning>{d.toLocaleString(undefined, { weekday: "short", month: "short", day: "numeric", hour: "numeric", minute: "2-digit" })}</time>;
}

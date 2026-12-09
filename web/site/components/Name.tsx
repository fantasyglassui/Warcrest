import { classColor } from "@/lib/format";

// A character's name in their class colour, with their title.
export default function Name({ name, cls, title, surname }: { name: string; cls?: string; title?: string; surname?: string }) {
  return (
    <span>
      <span style={{ color: classColor(cls), fontWeight: 600 }}>{name}{surname ? ` ${surname}` : ""}</span>
      {title && <span className="muted"> {title}</span>}
    </span>
  );
}

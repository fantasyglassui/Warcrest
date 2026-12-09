import type { EquippedItem, CharacterPictures } from "@/lib/blizzard";
import { classColor } from "@/lib/format";

const QUALITY: Record<string, string> = { POOR: "#9d9d9d", COMMON: "#e6e6e6", UNCOMMON: "#1eff00", RARE: "#0070dd", EPIC: "#a335ee", LEGENDARY: "#ff8000", ARTIFACT: "#e6cc80", HEIRLOOM: "#00ccff" };

// Blizzard's slot types, laid out like the in-game character window.
const LEFT = [["HEAD", "Head"], ["NECK", "Neck"], ["SHOULDER", "Shoulders"], ["BACK", "Back"], ["CHEST", "Chest"], ["SHIRT", "Shirt"], ["TABARD", "Tabard"], ["WRIST", "Wrists"]];
const RIGHT = [["HANDS", "Hands"], ["WAIST", "Waist"], ["LEGS", "Legs"], ["FEET", "Feet"], ["FINGER_1", "Finger"], ["FINGER_2", "Finger"], ["TRINKET_1", "Trinket"], ["TRINKET_2", "Trinket"]];
const BOTTOM = [["MAIN_HAND", "Main hand"], ["OFF_HAND", "Off hand"], ["RANGED", "Ranged"]];

function Slot({ type, label, item, icon, side }: { type: string; label: string; item?: EquippedItem; icon?: string; side: "l" | "r" | "b" }) {
  const color = QUALITY[item?.quality?.type ?? ""] ?? "var(--edge)";
  return (
    <div className={`pd-slot pd-${side}${item ? "" : " empty"}`} data-slot={type}>
      <div className="pd-icon" style={{ borderColor: item ? color : undefined, backgroundImage: icon ? `url(${icon})` : undefined }}>
        {!icon && item ? <span style={{ color }}>{(item.name ?? "?").charAt(0)}</span> : null}
      </div>
      <div className="pd-text">
        {item ? <div className="pd-name" style={{ color }}>{item.name}</div> : <div className="pd-name faint">{label}</div>}
        {item && <div className="pd-sub faint">{label}{item.level?.value ? ` · ${item.level.value}` : ""}</div>}
      </div>
      {item && (
        <div className="pd-tip" role="tooltip">
          <div style={{ color, fontWeight: 700 }}>{item.name}</div>
          {item.level?.value ? <div className="small" style={{ color: "#ffd100" }}>Item level {item.level.value}</div> : null}
          <div className="small">{label}</div>
          {item.enchantments?.map((e, i) => <div key={i} className="small good">{e.display_string}</div>)}
        </div>
      )}
    </div>
  );
}

// An armory-style character: Blizzard's picture of them in the middle, gear around it.
// Without a picture (Blizzard has none for low levels or hasn't drawn one), a class crest.
export default function PaperDoll({ gear, pictures, cls, icons, name }: {
  gear: EquippedItem[]; pictures?: CharacterPictures | null; cls?: string; icons: Map<number, string>; name: string;
}) {
  const by = new Map(gear.map((g) => [g.slot?.type ?? "", g]));
  const tint = classColor(cls);
  const slot = (side: "l" | "r" | "b") => ([type, label]: string[]) => {
    const item = by.get(type);
    return <Slot key={type} type={type} label={label} item={item} icon={item?.item?.id ? icons.get(item.item.id) : undefined} side={side} />;
  };
  return (
    <div className="paperdoll" style={{ ["--tint" as string]: tint }}>
      <div className="pd-col">{LEFT.map(slot("l"))}</div>
      <div className="pd-stage">
        <div className="pd-glow" />
        {pictures?.main ? (
          // eslint-disable-next-line @next/next/no-img-element
          <img className="pd-render" src={pictures.main} alt={`${name}, as Blizzard draws them`} />
        ) : (
          <div className="pd-crest" aria-hidden="true"><span>{(cls || "?").charAt(0)}</span></div>
        )}
        <div className="pd-bottom">{BOTTOM.map(slot("b"))}</div>
      </div>
      <div className="pd-col">{RIGHT.map(slot("r"))}</div>
    </div>
  );
}

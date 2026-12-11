// Talent specs by class, and the raid role each one usually fills.
import type { RaidRole } from "./schedule";

export const SPECS: Record<string, [string, RaidRole][]> = {
  WARRIOR: [["Arms", "melee"], ["Fury", "melee"], ["Protection", "tank"]],
  PALADIN: [["Holy", "healer"], ["Protection", "tank"], ["Retribution", "melee"]],
  HUNTER: [["Beast Mastery", "ranged"], ["Marksmanship", "ranged"], ["Survival", "ranged"]],
  ROGUE: [["Assassination", "melee"], ["Combat", "melee"], ["Subtlety", "melee"]],
  PRIEST: [["Discipline", "healer"], ["Holy", "healer"], ["Shadow", "ranged"]],
  SHAMAN: [["Elemental", "ranged"], ["Enhancement", "melee"], ["Restoration", "healer"]],
  MAGE: [["Arcane", "ranged"], ["Fire", "ranged"], ["Frost", "ranged"]],
  WARLOCK: [["Affliction", "ranged"], ["Demonology", "ranged"], ["Destruction", "ranged"]],
  DRUID: [["Balance", "ranged"], ["Feral (bear)", "tank"], ["Feral (cat)", "melee"], ["Restoration", "healer"]],
};

export const specsFor = (cls: string) => SPECS[(cls || "").toUpperCase()] ?? [];
// Short names for tight spots: "Prot", "Resto".
export const shortSpec = (spec: string) => spec.replace("Protection", "Prot").replace("Restoration", "Resto").replace("Retribution", "Ret")
  .replace("Beast Mastery", "BM").replace("Marksmanship", "MM").replace("Assassination", "Assa").replace("Discipline", "Disc")
  .replace("Enhancement", "Enh").replace("Elemental", "Ele").replace("Affliction", "Affli").replace("Demonology", "Demo")
  .replace("Destruction", "Destro").replace("Feral (bear)", "Bear").replace("Feral (cat)", "Cat");

import { NextResponse } from "next/server";

// /download/companion/windows (or mac, linux): the newest Warcrest Companion
// installer, from its GitHub release (tag companion-vX.Y.Z).
const FILES: Record<string, string> = {
  windows: "Warcrest-Companion-Setup.exe",
  mac: "Warcrest-Companion.dmg",
  linux: "Warcrest-Companion.AppImage",
};
const RELEASES = "https://github.com/fantasyglassui/Warcrest/releases";

export async function GET(_req: Request, { params }: { params: Promise<{ os: string }> }) {
  const { os } = await params;
  const file = FILES[os];
  if (!file) return NextResponse.redirect(RELEASES, 302);
  try {
    const res = await fetch("https://api.github.com/repos/fantasyglassui/Warcrest/releases?per_page=30", {
      headers: { Accept: "application/vnd.github+json", "User-Agent": "warcrest-site" },
      next: { revalidate: 600 },
    });
    const list = (await res.json()) as { tag_name: string; draft: boolean; assets: { name: string; browser_download_url: string }[] }[];
    const rel = Array.isArray(list) ? list.find((r) => r.tag_name.startsWith("companion-v") && !r.draft) : undefined;
    const asset = rel?.assets.find((a) => a.name === file);
    if (asset) return NextResponse.redirect(asset.browser_download_url, 302);
  } catch {
    // GitHub unreachable: the releases page instead.
  }
  return NextResponse.redirect(RELEASES, 302);
}

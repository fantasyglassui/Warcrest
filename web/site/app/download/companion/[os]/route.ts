import { NextResponse } from "next/server";

// /download/companion/windows (or mac, linux): the Warcrest Companion installer,
// from its GitHub release. Change VERSION with each Companion release
// (web/companion/src-tauri/tauri.conf.json).
const VERSION = "1.0.0";
const FILES: Record<string, string> = {
  windows: "Warcrest-Companion-Setup.exe",
  mac: "Warcrest-Companion.dmg",
  linux: "Warcrest-Companion.AppImage",
};
const RELEASES = "https://github.com/fantasyglassui/Warcrest/releases";

export async function GET(_req: Request, { params }: { params: Promise<{ os: string }> }) {
  const { os } = await params;
  const file = FILES[os];
  if (!file) return NextResponse.redirect(`${RELEASES}/tag/companion-v${VERSION}`, 302);
  return NextResponse.redirect(`${RELEASES}/download/companion-v${VERSION}/${file}`, 302);
}

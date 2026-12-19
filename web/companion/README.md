# Warcrest Companion

A small desktop app (Windows, Mac, Linux) that uploads the Warcrest add-on's
website export to warcrest-addon.com whenever you log out of WoW: Forever (or
/reload). It replaces the old PowerShell and shell uploader scripts, and picks
up their settings the first time it runs.

What it does, and nothing else:
- Reads one file: `SavedVariables/Warcrest.lua` in your World of Warcraft folder.
- Writes one file: `Interface/AddOns/Warcrest/Inbox.lua`, the guild website's news (sign-ups made on
  the website or in Discord, absences, raids planned on the site), fetched from `/api/inbox` every
  10 minutes. The game reads it when you log in or /reload. It holds only data, never code.
- Sends the export saved there (`WCX1:...`) to one address: the site's `/api/upload`,
  with your guild's upload key. Only when the export has changed.
- Keeps its settings in `Warcrest/companion.json` in your user settings folder.

Built with [Tauri](https://tauri.app): `src-tauri/src/core.rs` is the work (finding
the file, reading the export, uploading), `src-tauri/src/lib.rs` the window and the
icon by the clock, `ui/` the window's page.

## Building
- Here: `npm install`, then `npx tauri build` (Linux needs libwebkit2gtk-4.1-dev,
  libayatana-appindicator3-dev, librsvg2-dev, libxdo-dev). Tests: `cargo test` in `src-tauri`.
- For a release: change `version` in `src-tauri/tauri.conf.json` (and `Cargo.toml`), then
  run **Warcrest Companion** on GitHub's Actions page. It builds all three, runs the tests
  and makes a draft release `companion-vX.Y.Z`; publish it on the Releases page. The site's
  `/download/companion/windows` (`mac`, `linux`) point at the version in
  `web/site/app/download/companion/[os]/route.ts`: change it there too.

## Signing
Until the installers are signed, Windows shows "Windows protected your PC" (More info >
Run anyway) and macOS says it can't check the developer (System Settings > Privacy &
Security > Open Anyway).
- **Mac:** an Apple Developer account ($99 a year). Set the secrets APPLE_CERTIFICATE,
  APPLE_CERTIFICATE_PASSWORD, APPLE_SIGNING_IDENTITY, APPLE_ID, APPLE_PASSWORD and
  APPLE_TEAM_ID; the workflow signs and notarizes with them.
- **Windows:** applying for SignPath Foundation's free
  signing for open-source projects (see CODE_SIGNING_POLICY.md); once approved, the workflow sends the built installers to SignPath.

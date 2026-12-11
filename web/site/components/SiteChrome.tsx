import Link from "next/link";
import { currentUser } from "@/lib/auth";

export const DISCORD_URL = "https://discord.gg/qeSMwQWyPR";
// Adds the Warcrest bot to a Discord server. Its app ID is public (the same app as Discord sign-in).
// Permissions: view channels, send messages, embed links, read history, create threads, post in threads; plus slash commands.
export const BOT_INVITE_URL = "https://discord.com/oauth2/authorize?client_id=1580244388586455264&permissions=309237730304&scope=bot+applications.commands";
export const DOWNLOAD_URL = "https://www.curseforge.com/wow/addons/warcrest";
// The main site's pages are served at this same address (see next.config.mjs).
export const MAIN_SITE = "";

// The public header: the name, the main links, and sign-in (or your guilds when signed in).
export async function SiteHeader() {
  const user = await currentUser();
  return (
    <header className="topbar" style={{ background: "transparent", borderBottom: 0 }}>
      <div className="in">
        <Link href="/" className="wordmark">WARCREST</Link>
        <nav className="topnav">
          <Link href="/about">What is Warcrest?</Link>
          <Link href="/finder">Guild finder</Link>
          <Link href="/talents">Talents</Link>
          <Link href="/pugs">PUG raids</Link>
          <a href={`${MAIN_SITE}/changelog/`}>What's new</a>
          <a href={DISCORD_URL} target="_blank" rel="noopener noreferrer">Discord</a>
        </nav>
        <a className="btn" href={DOWNLOAD_URL} target="_blank" rel="noopener noreferrer">Download the add-on</a>
        {user ? <Link className="btn primary" href="/my-guilds">Your guilds</Link> : <Link className="btn primary" href="/signin">Sign in</Link>}
      </div>
    </header>
  );
}

export function SiteFooter() {
  return (
    <footer className="foot">
      <div className="in">
        <span className="wordmark" style={{ fontSize: 15 }}>WARCREST</span>
        <span className="faint">Made by Fantasy Glass UI · tested with The Imperium</span>
        <nav style={{ display: "flex", gap: 18, marginLeft: "auto", flexWrap: "wrap" }}>
          <a className="muted" href={`${MAIN_SITE}/changelog/`}>Changelog</a>
          <a className="muted" href={`${MAIN_SITE}/roadmap/`}>Roadmap</a>
          <a className="muted" href="/guilds/">Guild boards</a>
          <a className="muted" href={DOWNLOAD_URL} target="_blank" rel="noopener noreferrer">CurseForge</a>
          <a className="muted" href={DISCORD_URL} target="_blank" rel="noopener noreferrer">Discord</a>
          <a className="muted" href={BOT_INVITE_URL} target="_blank" rel="noopener noreferrer">Add the bot</a>
          <a className="muted" href="/privacy">Privacy</a>
          <a className="muted" href="/terms">Terms</a>
        </nav>
      </div>
    </footer>
  );
}

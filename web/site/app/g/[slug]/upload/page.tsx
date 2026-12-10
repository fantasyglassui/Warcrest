import { guildFor, latestExport, atLeast } from "@/lib/auth";
import { ago } from "@/lib/format";
import { uploadCode, newUploadKey } from "../actions";

export default async function Upload({ params, searchParams }: { params: Promise<{ slug: string }>; searchParams: Promise<{ ok?: string; error?: string; key?: string; new?: string }> }) {
  const { slug } = await params;
  const sp = await searchParams;
  const { guild, role } = await guildFor(slug);
  const ex = await latestExport(guild);
  const officer = role ? atLeast(role, "officer") : false;
  const site = process.env.SITE_URL || "";
  return (
    <>
      <div className="head"><div><div className="label">Data</div><h1>Upload from the add-on</h1></div>
        <span className="muted small">{ex ? `Last upload ${ago(ex.at)} by ${ex.by}` : "Nothing uploaded yet"}</span></div>
      {sp.new && <p className="notice">Your guild is on the site. Upload once from the add-on to fill it in, then share the join code (Settings) with your guild.</p>}
      {sp.ok && <p className="notice">{sp.ok}</p>}
      {sp.error && <p className="notice error">{sp.error}</p>}
      <div className="grid cols-2">
        <div className="card">
          <h2>Paste an export</h2>
          <ol className="muted small" style={{ paddingLeft: 18 }}>
            <li>In game, type <code>/wc export</code>.</li>
            <li>Click the box, press Ctrl+A then Ctrl+C.</li>
            <li>Paste it here and press Upload.</li>
          </ol>
          {role ? (
            <form action={uploadCode} className="list">
              <input type="hidden" name="slug" value={slug} />
              <textarea name="code" placeholder="WCX1:..." required />
              <button className="btn primary">Upload</button>
            </form>
          ) : <p className="muted">Join the guild on the site to upload.</p>}
        </div>
        <div className="card">
          <h2>Upload by itself with Warcrest Companion</h2>
          <p className="muted small">Warcrest saves an export when you log out of the game. Warcrest Companion watches for it and uploads it, so the site stays up to date without pasting. Warcrest itself never goes online; only the Companion sends it, and only to this site.</p>
          {officer && sp.key && (
            <div className="notice" style={{ marginBottom: 10 }}>
              <div className="small"><b>Your upload key</b> (shown once, keep it private, it's like a password):</div>
              <code style={{ wordBreak: "break-all" }}>{sp.key}</code>
            </div>
          )}
          {officer ? (
            <form action={newUploadKey} style={{ marginBottom: 12 }}>
              <input type="hidden" name="slug" value={slug} />
              <button className="btn">{guild.upload_token_hash ? "Make a new upload key (the old one stops working)" : "Make an upload key"}</button>
            </form>
          ) : <p className="small">Ask an officer for the guild's upload key.</p>}
          <div className="label" style={{ margin: "10px 0 6px" }}>Warcrest Companion</div>
          <p className="small muted" style={{ marginTop: 0 }}>A small app that uploads for you whenever you log out of WoW (or /reload). It reads one file in your WoW folder and talks only to this website. Free and open source.</p>
          <div className="row" style={{ display: "flex", gap: 8, flexWrap: "wrap", margin: "8px 0" }}>
            <a className="btn primary" href="/download/companion/windows">Download for Windows</a>
            <a className="btn" href="/download/companion/mac">Mac</a>
            <a className="btn" href="/download/companion/linux">Linux</a>
          </div>
          <ol className="small muted" style={{ paddingLeft: 18, margin: "6px 0 0" }}>
            <li>Install it and open it.</li>
            <li>Paste the upload key above. It finds your WoW folder by itself (or click Browse).</li>
            <li>That's it: it waits by the clock and starts with your computer.</li>
          </ol>
          <p className="faint small" style={{ margin: "8px 0 0" }}><a href="https://github.com/fantasyglassui/Warcrest/blob/main/CODE_SIGNING_POLICY.md" target="_blank" rel="noopener noreferrer">Code signing policy</a> · <a href="/privacy">Privacy</a> · <a href="https://github.com/fantasyglassui/Warcrest/tree/main/web/companion" target="_blank" rel="noopener noreferrer">Source code</a></p>
        </div>
      </div>
    </>
  );
}

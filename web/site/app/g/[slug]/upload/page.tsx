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
          <h2>Companion app: upload by itself</h2>
          <p className="muted small">Warcrest saves an export when you log out of the game. The companion app watches for it and uploads it, so the site stays up to date without pasting. Warcrest itself never goes online; only the companion app sends it, and only to this site.</p>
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
          <div className="label" style={{ margin: "10px 0 4px" }}>Windows</div>
          <p className="small muted">Download <a href="/warcrest-uploader.ps1" download>warcrest-uploader.ps1</a>, right-click it and choose <i>Run with PowerShell</i>. The first time, it asks for the site address (press Enter for <code>{site || "https://www.warcrest-addon.com"}</code>), the upload key and your WoW folder.</p>
          <div className="label" style={{ margin: "10px 0 4px" }}>Mac</div>
          <p className="small muted">Download <a href="/warcrest-uploader.sh" download>warcrest-uploader.sh</a>, then in Terminal: <code>bash ~/Downloads/warcrest-uploader.sh</code></p>
        </div>
      </div>
    </>
  );
}

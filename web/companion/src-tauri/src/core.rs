//! What the Companion does, apart from its window: find Warcrest's saved data,
//! read the website export the add-on saves there when you log out (or /reload),
//! and upload it to the guild's site with the guild's upload key.
//!
//! It reads one file (Warcrest.lua in a SavedVariables folder) and talks to one
//! address (the site's /api/upload). Nothing else.

use regex::Regex;
use serde::{Deserialize, Serialize};
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::OnceLock;
use std::time::SystemTime;
use walkdir::WalkDir;

pub const DEFAULT_SITE: &str = "https://www.warcrest-addon.com";

#[derive(Clone, Debug, Default, Serialize, Deserialize, PartialEq)]
pub struct Config {
    #[serde(default)]
    pub site: String,
    #[serde(default)]
    pub key: String,
    #[serde(default)]
    pub wow: String,
    /// The export last uploaded (a short fingerprint), so the same one isn't sent twice.
    #[serde(default)]
    pub last: String,
    /// When the last upload went through, and what it said.
    #[serde(default)]
    pub last_upload_at: String,
    #[serde(default)]
    pub last_result: String,
}

impl Config {
    pub fn ready(&self) -> bool {
        self.key.starts_with("wck_") && !self.wow.is_empty()
    }
    pub fn site(&self) -> String {
        let s = if self.site.trim().is_empty() { DEFAULT_SITE.to_string() } else { self.site.trim().trim_end_matches('/').to_string() };
        // The site moved from app.warcrest-addon.com to www.warcrest-addon.com.
        s.replace("//app.warcrest-addon.com", "//www.warcrest-addon.com")
    }
}

pub fn config_path() -> PathBuf {
    dirs::config_dir().unwrap_or_else(std::env::temp_dir).join("Warcrest").join("companion.json")
}

/// The saved settings, or those of the old PowerShell or shell uploader the
/// first time, so nobody has to set it up again.
pub fn load_config() -> Config {
    if let Ok(text) = fs::read_to_string(config_path()) {
        if let Ok(c) = serde_json::from_str::<Config>(&text) {
            return c;
        }
    }
    old_uploader_config().unwrap_or_default()
}

pub fn save_config(c: &Config) -> Result<(), String> {
    let p = config_path();
    if let Some(dir) = p.parent() {
        fs::create_dir_all(dir).map_err(|e| e.to_string())?;
    }
    fs::write(&p, serde_json::to_string_pretty(c).map_err(|e| e.to_string())?).map_err(|e| e.to_string())?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let _ = fs::set_permissions(&p, fs::Permissions::from_mode(0o600)); // the key is like a password
    }
    Ok(())
}

fn old_uploader_config() -> Option<Config> {
    // Windows: %APPDATA%\Warcrest\uploader.json { site, key, wow }
    if let Some(dir) = dirs::config_dir() {
        if let Ok(text) = fs::read_to_string(dir.join("Warcrest").join("uploader.json")) {
            if let Ok(v) = serde_json::from_str::<serde_json::Value>(text.trim_start_matches('\u{feff}')) {
                let get = |k: &str| v.get(k).and_then(|x| x.as_str()).unwrap_or("").to_string();
                return Some(Config { site: get("site"), key: get("key"), wow: get("wow"), ..Default::default() });
            }
        }
    }
    // Mac and Linux: ~/.warcrest-uploader, shell lines SITE=... KEY=... WOW=...
    let home = dirs::home_dir()?;
    let text = fs::read_to_string(home.join(".warcrest-uploader")).ok()?;
    let mut c = Config::default();
    for line in text.lines() {
        if let Some((k, v)) = line.split_once('=') {
            let v = unquote_shell(v);
            match k {
                "SITE" => c.site = v,
                "KEY" => c.key = v,
                "WOW" => c.wow = v,
                _ => {}
            }
        }
    }
    Some(c)
}

/// printf %q output back to plain text (backslash escapes and $'...' quoting).
fn unquote_shell(v: &str) -> String {
    let v = v.trim();
    let v = v.strip_prefix("$'").and_then(|x| x.strip_suffix('\'')).unwrap_or(v);
    let v = v.strip_prefix('\'').and_then(|x| x.strip_suffix('\'')).unwrap_or(v);
    let mut out = String::new();
    let mut chars = v.chars();
    while let Some(ch) = chars.next() {
        if ch == '\\' {
            if let Some(n) = chars.next() {
                out.push(n);
            }
        } else {
            out.push(ch);
        }
    }
    out
}

/// Where World of Warcraft usually is, best guess first.
pub fn wow_candidates() -> Vec<PathBuf> {
    let mut out: Vec<PathBuf> = Vec::new();
    #[cfg(windows)]
    {
        use winreg::enums::HKEY_LOCAL_MACHINE;
        use winreg::RegKey;
        let hklm = RegKey::predef(HKEY_LOCAL_MACHINE);
        for key in [
            "SOFTWARE\\WOW6432Node\\Blizzard Entertainment\\World of Warcraft",
            "SOFTWARE\\Blizzard Entertainment\\World of Warcraft",
        ] {
            if let Ok(k) = hklm.open_subkey(key) {
                if let Ok(p) = k.get_value::<String, _>("InstallPath") {
                    out.push(wow_root(Path::new(&p)));
                }
            }
        }
        for drive in ["C", "D", "E", "F", "G", "H"] {
            for rest in ["Program Files (x86)\\World of Warcraft", "Program Files\\World of Warcraft", "World of Warcraft",
                "Games\\World of Warcraft", "Battle.net\\World of Warcraft", "Blizzard\\World of Warcraft"] {
                out.push(PathBuf::from(format!("{drive}:\\{rest}")));
            }
        }
    }
    #[cfg(target_os = "macos")]
    {
        out.push(PathBuf::from("/Applications/World of Warcraft"));
        if let Some(h) = dirs::home_dir() {
            out.push(h.join("Applications").join("World of Warcraft"));
        }
    }
    #[cfg(all(unix, not(target_os = "macos")))]
    {
        if let Some(h) = dirs::home_dir() {
            for rest in [
                "Games/world-of-warcraft/drive_c/Program Files (x86)/World of Warcraft",
                "Games/battlenet/drive_c/Program Files (x86)/World of Warcraft",
                ".wine/drive_c/Program Files (x86)/World of Warcraft",
            ] {
                out.push(h.join(rest));
            }
        }
    }
    out
}

/// "...\World of Warcraft\_forever_\" -> "...\World of Warcraft"
pub fn wow_root(p: &Path) -> PathBuf {
    let p = p.to_path_buf();
    match p.file_name().and_then(|n| n.to_str()) {
        Some(n) if n.starts_with('_') && n.ends_with('_') => p.parent().map(Path::to_path_buf).unwrap_or(p),
        _ => p,
    }
}

/// The first likely WoW folder that exists, preferring one that already has Warcrest's data.
pub fn detect_wow() -> Option<PathBuf> {
    let found: Vec<PathBuf> = wow_candidates().into_iter().filter(|p| p.is_dir()).collect();
    found.iter().find(|p| find_saved(p).is_some()).cloned().or_else(|| found.into_iter().next())
}

/// Warcrest's saved data (Warcrest.lua in a SavedVariables folder) under the WoW
/// folder: the most recently written one, if there are several accounts.
pub fn find_saved(wow: &Path) -> Option<(PathBuf, SystemTime)> {
    let mut best: Option<(PathBuf, SystemTime)> = None;
    for entry in WalkDir::new(wow).max_depth(7).follow_links(false).into_iter().filter_map(Result::ok) {
        if entry.file_name() != "Warcrest.lua" || !entry.file_type().is_file() {
            continue;
        }
        let in_saved = entry.path().parent().and_then(|p| p.file_name()).map(|n| n == "SavedVariables").unwrap_or(false);
        if !in_saved {
            continue;
        }
        if let Some(t) = entry.metadata().ok().and_then(|m| m.modified().ok()) {
            if best.as_ref().map(|(_, bt)| t > *bt).unwrap_or(true) {
                best = Some((entry.path().to_path_buf(), t));
            }
        }
    }
    best
}

/// The website export in Warcrest's saved data, if the add-on saved one.
pub fn extract_export(text: &str) -> Option<String> {
    static RE: OnceLock<Regex> = OnceLock::new();
    let re = RE.get_or_init(|| Regex::new(r#"\["siteExport"\]\s*=\s*"(WCX1:[A-Za-z0-9+/=]+)""#).unwrap());
    re.captures(text).map(|c| c[1].to_string())
}

/// A short fingerprint of an export (so the same one isn't uploaded twice).
pub fn fingerprint(code: &str) -> String {
    // FNV-1a, 64 bits: enough to tell exports apart.
    let mut h: u64 = 0xcbf29ce484222325;
    for b in code.as_bytes() {
        h ^= *b as u64;
        h = h.wrapping_mul(0x100000001b3);
    }
    format!("{:016x}:{}", h, code.len())
}

#[derive(Clone, Debug, Serialize, Deserialize, Default)]
pub struct Uploaded {
    #[serde(default)]
    pub members: u64,
    #[serde(default)]
    pub kills: u64,
    #[serde(default)]
    pub raids: u64,
}

/// Upload an export. Errors are written for people, as the site gives them.
pub async fn upload(site: &str, key: &str, code: &str) -> Result<Uploaded, String> {
    let client = reqwest::Client::builder()
        .timeout(std::time::Duration::from_secs(60))
        .user_agent(concat!("WarcrestCompanion/", env!("CARGO_PKG_VERSION")))
        .build()
        .map_err(|e| e.to_string())?;
    let res = client
        .post(format!("{site}/api/upload"))
        .bearer_auth(key)
        .header("Content-Type", "text/plain")
        .body(code.to_string())
        .send()
        .await
        .map_err(|e| {
            if e.is_timeout() || e.is_connect() {
                "Couldn't reach the website. Check your internet connection; it tries again by itself.".to_string()
            } else {
                format!("Couldn't reach the website ({e}).")
            }
        })?;
    let status = res.status();
    let body: serde_json::Value = res.json().await.unwrap_or(serde_json::Value::Null);
    if status.is_success() {
        return Ok(serde_json::from_value(body).unwrap_or_default());
    }
    Err(body
        .get("error")
        .and_then(|e| e.as_str())
        .map(str::to_string)
        .unwrap_or_else(|| format!("The website said no ({status}).")))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_the_export_from_saved_data() {
        let text = "WarcrestDB = {\n[\"guilds\"] = {\n[\"Imperium\"] = {\n[\"siteExport\"] = \"WCX1:eyJ2IjoxfQ==\",\n[\"siteExportAt\"] = 1765000000,\n},\n},\n}";
        assert_eq!(extract_export(text).as_deref(), Some("WCX1:eyJ2IjoxfQ=="));
        assert_eq!(extract_export("WarcrestDB = {}"), None);
        assert_eq!(extract_export("[\"siteExport\"] = \"something else\""), None);
    }

    #[test]
    fn finds_the_newest_saved_data() {
        let root = std::env::temp_dir().join(format!("wcc-test-{}", std::process::id()));
        let a = root.join("_forever_/WTF/Account/ONE/SavedVariables");
        let b = root.join("_forever_/WTF/Account/TWO/SavedVariables");
        let c = root.join("_forever_/WTF/Account/TWO/Realm/Char/SavedVariables");
        for d in [&a, &b, &c] {
            fs::create_dir_all(d).unwrap();
        }
        fs::write(a.join("Warcrest.lua"), "old").unwrap();
        std::thread::sleep(std::time::Duration::from_millis(30));
        fs::write(b.join("Warcrest.lua"), "new").unwrap();
        fs::write(b.join("Other.lua"), "x").unwrap();
        let (p, _) = find_saved(&root).unwrap();
        assert!(p.ends_with("TWO/SavedVariables/Warcrest.lua"));
        assert!(find_saved(&root.join("nowhere")).is_none());
        let _ = fs::remove_dir_all(&root);
    }

    #[test]
    fn the_game_folder_not_the_flavour_folder() {
        assert_eq!(wow_root(Path::new("/x/World of Warcraft/_forever_")), PathBuf::from("/x/World of Warcraft"));
        assert_eq!(wow_root(Path::new("/x/World of Warcraft")), PathBuf::from("/x/World of Warcraft"));
    }

    #[test]
    fn site_address() {
        let c = Config { site: "https://app.warcrest-addon.com/".into(), ..Default::default() };
        assert_eq!(c.site(), "https://www.warcrest-addon.com");
        assert_eq!(Config::default().site(), DEFAULT_SITE);
    }

    #[test]
    fn old_shell_settings() {
        assert_eq!(unquote_shell("/Applications/World\\ of\\ Warcraft"), "/Applications/World of Warcraft");
        assert_eq!(unquote_shell("wck_abc"), "wck_abc");
    }

    #[test]
    fn fingerprints_differ() {
        assert_ne!(fingerprint("WCX1:aaaa"), fingerprint("WCX1:aaab"));
        assert_eq!(fingerprint("WCX1:aaaa"), fingerprint("WCX1:aaaa"));
    }
}

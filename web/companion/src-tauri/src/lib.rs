//! Warcrest Companion: a small window (and an icon by the clock) that uploads
//! the Warcrest add-on's website export whenever you log out of WoW or /reload.

mod core;

use serde::Serialize;
use std::sync::Mutex;
use std::time::{Duration, Instant};
use tauri::menu::{Menu, MenuItem};
use tauri::tray::{MouseButton, MouseButtonState, TrayIconBuilder, TrayIconEvent};
use tauri::{AppHandle, Emitter, Manager, State, WindowEvent};
use tauri_plugin_autostart::{MacosLauncher, ManagerExt};

const CHECK_EVERY: Duration = Duration::from_secs(15);
const RETRY_AFTER: Duration = Duration::from_secs(300);
/// How often the website's news (sign-ups, absences) is brought into the game's Inbox.lua.
const INBOX_EVERY: Duration = Duration::from_secs(600);

#[derive(Clone, Serialize, Default)]
struct Status {
    /// "setup", "waiting" (no export found yet), "watching", "uploading" or "error"
    state: String,
    message: String,
    file: String,
    last_upload_at: String,
    last_result: String,
    /// When the website's news last reached the game ("" if never).
    inbox_at: String,
}

struct App {
    config: Mutex<core::Config>,
    status: Mutex<Status>,
    /// When an upload last failed (and of which export), to wait before trying again.
    failed: Mutex<Option<(String, Instant)>>,
    busy: Mutex<bool>,
    /// When the website's news was last fetched.
    inbox: Mutex<Option<Instant>>,
}

#[derive(Serialize)]
struct View {
    status: Status,
    site: String,
    wow: String,
    key_hint: String,
    has_key: bool,
    autostart: bool,
    version: String,
}

fn masked(key: &str) -> String {
    if key.len() < 10 { return String::new(); }
    format!("{}…{}", &key[..6], &key[key.len() - 4..])
}

fn view(app: &AppHandle, st: &App) -> View {
    let c = st.config.lock().unwrap().clone();
    View {
        status: st.status.lock().unwrap().clone(),
        site: c.site(),
        wow: c.wow.clone(),
        key_hint: masked(&c.key),
        has_key: c.key.starts_with("wck_"),
        autostart: app.autolaunch().is_enabled().unwrap_or(false),
        version: env!("CARGO_PKG_VERSION").to_string(),
    }
}

fn set_status(app: &AppHandle, f: impl FnOnce(&mut Status)) {
    let st = app.state::<App>();
    let s = {
        let mut s = st.status.lock().unwrap();
        f(&mut s);
        s.clone()
    };
    if let Some(tray) = app.tray_by_id("main") {
        let tip = match s.state.as_str() {
            "error" => format!("Warcrest Companion: {}", s.message),
            "setup" => "Warcrest Companion: not set up yet".to_string(),
            _ if !s.last_upload_at.is_empty() => format!("Warcrest Companion: last upload {}", s.last_upload_at),
            _ => "Warcrest Companion: watching for your next logout".to_string(),
        };
        let _ = tray.set_tooltip(Some(&tip));
    }
    let _ = app.emit("status", s);
}

fn now_text() -> String {
    chrono::Local::now().format("%b %-d, %-I:%M %p").to_string()
}

/// Look at Warcrest's saved data and upload the export if it's new.
/// force: upload even if this export was uploaded already ("Upload now").
async fn check(app: &AppHandle, force: bool) {
    let st = app.state::<App>();
    {
        let mut busy = st.busy.lock().unwrap();
        if *busy { return; }
        *busy = true;
    }
    let result = check_inner(app, force).await;
    *st.busy.lock().unwrap() = false;
    if let Err(msg) = result {
        set_status(app, |s| { s.state = "error".into(); s.message = msg; });
    }
}

async fn check_inner(app: &AppHandle, force: bool) -> Result<(), String> {
    let st = app.state::<App>();
    let cfg = st.config.lock().unwrap().clone();
    if !cfg.ready() {
        set_status(app, |s| { s.state = "setup".into(); s.message = String::new(); });
        return Ok(());
    }
    let wow = std::path::PathBuf::from(&cfg.wow);
    if !wow.is_dir() {
        return Err("Your World of Warcraft folder isn't there any more. Pick it again in Settings.".into());
    }
    let Some((file, _modified)) = core::find_saved(&wow) else {
        set_status(app, |s| {
            s.state = "waiting".into();
            s.file = String::new();
            s.message = "Warcrest's saved data isn't in this folder yet. Log in to WoW with Warcrest, then log out (or /reload).".into();
        });
        return Ok(());
    };
    let text = std::fs::read_to_string(&file).map_err(|e| format!("Couldn't read Warcrest's saved data ({e})."))?;
    let file_text = file.display().to_string();
    let Some(code) = core::extract_export(&text) else {
        set_status(app, |s| {
            s.state = "waiting".into();
            s.file = file_text;
            s.message = "No export saved yet. In WoW, make sure you're in a guild, then log out or /reload.".into();
        });
        return Ok(());
    };
    let print = core::fingerprint(&code);
    if !force && print == cfg.last {
        set_status(app, |s| {
            if s.state != "error" { s.state = "watching".into(); s.message = String::new(); }
            s.file = file_text;
            s.last_upload_at = cfg.last_upload_at.clone();
            s.last_result = cfg.last_result.clone();
        });
        return Ok(());
    }
    if !force {
        if let Some((p, at)) = st.failed.lock().unwrap().as_ref() {
            if *p == print && at.elapsed() < RETRY_AFTER { return Ok(()); }
        }
    }
    set_status(app, |s| { s.state = "uploading".into(); s.message = "Uploading…".into(); s.file = file_text.clone(); });
    match core::upload(&cfg.site(), &cfg.key, &code).await {
        Ok(up) => {
            *st.failed.lock().unwrap() = None;
            let result = format!("{} members, {} raids, {} kills", up.members, up.raids, up.kills);
            let at = now_text();
            {
                let mut c = st.config.lock().unwrap();
                c.last = print;
                c.last_upload_at = at.clone();
                c.last_result = result.clone();
                core::save_config(&c)?;
            }
            set_status(app, |s| {
                s.state = "watching".into();
                s.message = String::new();
                s.last_upload_at = at;
                s.last_result = result;
            });
            Ok(())
        }
        Err(e) => {
            *st.failed.lock().unwrap() = Some((print, Instant::now()));
            Err(e)
        }
    }
}

/// Every INBOX_EVERY: fetch the website's news and write it to the add-on's
/// Inbox.lua, which the game reads at login and /reload. Quietly: a failure
/// here only means the game shows older news, so it just tries again later.
async fn sync_inbox(app: &AppHandle) {
    let st = app.state::<App>();
    {
        let mut at = st.inbox.lock().unwrap();
        if at.map(|t| t.elapsed() < INBOX_EVERY).unwrap_or(false) { return; }
        *at = Some(Instant::now());
    }
    let cfg = st.config.lock().unwrap().clone();
    if !cfg.ready() { return; }
    let Some((saved, _)) = core::find_saved(std::path::Path::new(&cfg.wow)) else { return };
    let Some(dir) = core::addon_dir(&saved) else { return };
    let Ok(news) = core::fetch_inbox(&cfg.site(), &cfg.key).await else { return };
    if core::write_inbox(&dir, &news).is_ok() {
        set_status(app, |s| s.inbox_at = now_text());
    }
}

#[tauri::command]
fn get_view(app: AppHandle, st: State<App>) -> View {
    view(&app, &st)
}

#[tauri::command]
fn detect_wow() -> Option<String> {
    core::detect_wow().map(|p| p.display().to_string())
}

/// Does this folder look like the WoW folder? "found" (Warcrest's data is there),
/// "game" (no Warcrest data yet) or "" (not a folder).
#[tauri::command]
fn check_folder(path: String) -> String {
    let p = core::wow_root(std::path::Path::new(&path));
    if !p.is_dir() { return String::new(); }
    if core::find_saved(&p).is_some() { "found".into() } else { "game".into() }
}

#[tauri::command]
async fn save_setup(app: AppHandle, key: String, wow: String, autostart: bool) -> Result<View, String> {
    let key = key.trim().to_string();
    let st = app.state::<App>();
    {
        let mut c = st.config.lock().unwrap();
        if !key.is_empty() {
            if !key.starts_with("wck_") || key.len() < 20 {
                return Err("That isn't an upload key. Copy it from your guild's Upload page on warcrest-addon.com; it starts with wck_.".into());
            }
            if key != c.key { c.last.clear(); }
            c.key = key;
        } else if !c.key.starts_with("wck_") {
            return Err("Paste your guild's upload key first.".into());
        }
        let root = core::wow_root(std::path::Path::new(wow.trim()));
        if !root.is_dir() {
            return Err("Pick your World of Warcraft folder.".into());
        }
        let root = root.display().to_string();
        if root != c.wow { c.last.clear(); }
        c.wow = root;
        if c.site.is_empty() { c.site = core::DEFAULT_SITE.into(); }
        core::save_config(&c)?;
    }
    let al = app.autolaunch();
    let _ = if autostart { al.enable() } else { al.disable() };
    *st.failed.lock().unwrap() = None;
    check(&app, false).await;
    Ok(view(&app, &st))
}

#[tauri::command]
async fn upload_now(app: AppHandle) -> View {
    check(&app, true).await;
    *app.state::<App>().inbox.lock().unwrap() = None;
    sync_inbox(&app).await;
    let st = app.state::<App>();
    view(&app, &st)
}

#[tauri::command]
fn set_autostart(app: AppHandle, on: bool) -> bool {
    let al = app.autolaunch();
    let _ = if on { al.enable() } else { al.disable() };
    al.is_enabled().unwrap_or(false)
}

fn show(app: &AppHandle) {
    if let Some(w) = app.get_webview_window("main") {
        let _ = w.unminimize();
        let _ = w.show();
        let _ = w.set_focus();
    }
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    tauri::Builder::default()
        .plugin(tauri_plugin_single_instance::init(|app, _args, _cwd| show(app)))
        .plugin(tauri_plugin_autostart::init(MacosLauncher::LaunchAgent, Some(vec!["--hidden"])))
        .plugin(tauri_plugin_dialog::init())
        .plugin(tauri_plugin_opener::init())
        .manage(App {
            config: Mutex::new(core::load_config()),
            status: Mutex::new(Status { state: "setup".into(), ..Default::default() }),
            failed: Mutex::new(None),
            busy: Mutex::new(false),
            inbox: Mutex::new(None),
        })
        .invoke_handler(tauri::generate_handler![get_view, detect_wow, check_folder, save_setup, upload_now, set_autostart])
        .setup(|app| {
            let handle = app.handle().clone();
            // The icon by the clock.
            let open = MenuItem::with_id(app, "open", "Open Warcrest Companion", true, None::<&str>)?;
            let upload = MenuItem::with_id(app, "upload", "Upload now", true, None::<&str>)?;
            let quit = MenuItem::with_id(app, "quit", "Quit", true, None::<&str>)?;
            let menu = Menu::with_items(app, &[&open, &upload, &quit])?;
            TrayIconBuilder::with_id("main")
                .icon(app.default_window_icon().cloned().expect("an app icon"))
                .tooltip("Warcrest Companion")
                .menu(&menu)
                .show_menu_on_left_click(false)
                .on_menu_event(|app, e| match e.id.as_ref() {
                    "open" => show(app),
                    "upload" => {
                        let a = app.clone();
                        tauri::async_runtime::spawn(async move { check(&a, true).await });
                    }
                    "quit" => app.exit(0),
                    _ => {}
                })
                .on_tray_icon_event(|tray, e| {
                    if let TrayIconEvent::Click { button: MouseButton::Left, button_state: MouseButtonState::Up, .. } = e {
                        show(tray.app_handle());
                    }
                })
                .build(app)?;
            // Started with the computer: stay by the clock unless setup is needed.
            let hidden = std::env::args().any(|a| a == "--hidden");
            let ready = app.state::<App>().config.lock().unwrap().ready();
            if hidden && ready {
                if let Some(w) = app.get_webview_window("main") { let _ = w.hide(); }
            }
            // Keep an eye on Warcrest's saved data, and bring the website's news in.
            tauri::async_runtime::spawn(async move {
                loop {
                    check(&handle, false).await;
                    sync_inbox(&handle).await;
                    tokio::time::sleep(CHECK_EVERY).await;
                }
            });
            Ok(())
        })
        .on_window_event(|w, e| {
            // Closing the window keeps it running by the clock; Quit is in the icon's menu.
            if let WindowEvent::CloseRequested { api, .. } = e {
                api.prevent_close();
                let _ = w.hide();
                let _ = w.emit("hidden", ());
            }
        })
        .run(tauri::generate_context!())
        .expect("Warcrest Companion couldn't start");
}

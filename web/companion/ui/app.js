// Warcrest Companion's window. The work is done by the app itself (src-tauri);
// this only shows it and passes on what you type.
const { invoke } = window.__TAURI__.core;
const { listen } = window.__TAURI__.event;
const { open } = window.__TAURI__.dialog;
const { openUrl } = window.__TAURI__.opener;
const $ = (id) => document.getElementById(id);

let current = null;

const STATES = {
  watching: ["", "Watching for your next logout"],
  waiting: ["warn", "Waiting for Warcrest's export"],
  uploading: ["busy", "Uploading…"],
  error: ["bad", "Upload didn't go through"],
  setup: ["warn", "Not set up yet"],
};

function showStatus(s) {
  const [cls, text] = STATES[s.state] || STATES.watching;
  $("dot").className = "dot " + cls;
  $("stateText").textContent = text;
  $("message").textContent = s.message || "";
  $("last").textContent = s.last_upload_at ? `${s.last_upload_at}: ${s.last_result}` : "Not yet";
  // Sign-ups from the website and Discord, written for the game to read at login or /reload.
  $("inbox").textContent = s.inbox_at ? `${s.inbox_at} (the game shows it after you log in or /reload)` : "Not yet";
  $("file").textContent = s.file || (current && current.wow) || "";
}

function render(v) {
  current = v;
  $("version").textContent = "Version " + v.version;
  $("site").textContent = v.site.replace(/^https?:\/\//, "");
  $("auto2").checked = v.autostart;
  const needsSetup = !v.has_key || !v.wow;
  if (needsSetup && $("setup").hidden && $("status").hidden) openSetup(false);
  else if (!needsSetup && $("setup").hidden) { $("status").hidden = false; }
  showStatus(v.status);
}

async function checkFolder() {
  const path = $("wow").value.trim();
  const hint = $("wowHint");
  if (!path) { hint.className = "hint"; hint.textContent = "Pick the folder you installed World of Warcraft in."; return; }
  const r = await invoke("check_folder", { path });
  if (r === "found") { hint.className = "hint ok"; hint.textContent = "Found Warcrest's saved data here."; }
  else if (r === "game") { hint.className = "hint warn"; hint.textContent = "No Warcrest data here yet. That's fine if you haven't logged in with Warcrest since installing it; otherwise check the folder."; }
  else { hint.className = "hint warn"; hint.textContent = "That folder doesn't exist."; }
}

async function openSetup(editing) {
  $("status").hidden = true;
  $("setup").hidden = false;
  $("cancel").hidden = !editing;
  $("setupError").hidden = true;
  $("key").value = "";
  if (editing && current && current.has_key) {
    $("key").placeholder = `Saved (${current.key_hint}). Leave empty to keep it.`;
  }
  $("auto").checked = current ? (current.autostart || !current.has_key) : true;
  $("wow").value = (current && current.wow) || "";
  if (!$("wow").value) {
    const found = await invoke("detect_wow");
    if (found) $("wow").value = found;
  }
  checkFolder();
}

$("showKey").onclick = () => {
  const k = $("key");
  k.type = k.type === "password" ? "text" : "password";
  $("showKey").textContent = k.type === "password" ? "Show" : "Hide";
};
$("whereKey").onclick = (e) => { e.preventDefault(); openUrl((current && current.site) || "https://www.warcrest-addon.com"); };
$("browse").onclick = async () => {
  const picked = await open({ directory: true, title: "Your World of Warcraft folder", defaultPath: $("wow").value || undefined });
  if (picked) { $("wow").value = picked; checkFolder(); }
};
$("wow").onchange = checkFolder;
$("cancel").onclick = () => { $("setup").hidden = true; $("status").hidden = false; };
$("save").onclick = async () => {
  $("save").disabled = true;
  $("setupError").hidden = true;
  try {
    const v = await invoke("save_setup", { key: $("key").value, wow: $("wow").value, autostart: $("auto").checked });
    $("setup").hidden = true;
    $("status").hidden = false;
    render(v);
  } catch (err) {
    $("setupError").textContent = String(err);
    $("setupError").hidden = false;
  } finally {
    $("save").disabled = false;
  }
};
$("uploadNow").onclick = async () => {
  $("uploadNow").disabled = true;
  try { render(await invoke("upload_now")); } finally { $("uploadNow").disabled = false; }
};
$("openSite").onclick = () => openUrl((current && current.site) || "https://www.warcrest-addon.com");
$("settings").onclick = () => openSetup(true);
$("auto2").onchange = async () => { $("auto2").checked = await invoke("set_autostart", { on: $("auto2").checked }); };

listen("status", (e) => showStatus(e.payload));
invoke("get_view").then(render);

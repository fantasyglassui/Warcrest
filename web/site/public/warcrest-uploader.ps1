# Warcrest companion uploader (Windows).
# Watches Warcrest's saved data and uploads the website export the add-on saves
# when you log out (or /reload). Only sends to the site address you give it.
# Run: right-click > Run with PowerShell. Leave the window open (or minimised).

$ErrorActionPreference = "Stop"
$configDir = Join-Path $env:APPDATA "Warcrest"
$configFile = Join-Path $configDir "uploader.json"
New-Item -ItemType Directory -Force -Path $configDir | Out-Null

function Read-Config {
  if (Test-Path $configFile) { return Get-Content $configFile -Raw | ConvertFrom-Json }
  Write-Host "Warcrest uploader: first-time setup" -ForegroundColor Yellow
  $site = (Read-Host "Website address [https://www.warcrest-addon.com]").TrimEnd("/")
  if (-not $site) { $site = "https://www.warcrest-addon.com" }
  $key = Read-Host "Upload key (from the site's Upload page, starts with wck_)"
  $default = "C:\Program Files (x86)\World of Warcraft"
  $wow = Read-Host "Your World of Warcraft folder [$default]"
  if (-not $wow) { $wow = $default }
  $cfg = [pscustomobject]@{ site = $site; key = $key; wow = $wow; last = "" }
  $cfg | ConvertTo-Json | Set-Content $configFile
  return $cfg
}

$cfg = Read-Config
# The site moved from app.warcrest-addon.com to www.warcrest-addon.com.
$cfg.site = $cfg.site -replace "//app\.warcrest-addon\.com", "//www.warcrest-addon.com"
Write-Host "Watching $($cfg.wow) for Warcrest exports. Uploads to $($cfg.site). Close this window to stop." -ForegroundColor Green

while ($true) {
  try {
    $file = Get-ChildItem -Path $cfg.wow -Recurse -Depth 6 -Filter "Warcrest.lua" -ErrorAction SilentlyContinue |
      Where-Object { $_.FullName -match "\\SavedVariables\\Warcrest\.lua$" } |
      Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($file) {
      $stamp = $file.LastWriteTimeUtc.ToString("o")
      if ($stamp -ne $cfg.last) {
        $text = Get-Content $file.FullName -Raw
        $m = [regex]::Match($text, '\["siteExport"\]\s*=\s*"(WCX1:[A-Za-z0-9+/=]+)"')
        if ($m.Success) {
          $res = Invoke-RestMethod -Method Post -Uri "$($cfg.site)/api/upload" -Body $m.Groups[1].Value `
            -ContentType "text/plain" -Headers @{ Authorization = "Bearer $($cfg.key)" }
          Write-Host "$(Get-Date -Format t)  Uploaded: $($res.members) members, $($res.kills) kills, $($res.raids) raids."
        }
        $cfg.last = $stamp
        $cfg | ConvertTo-Json | Set-Content $configFile
      }
    }
  } catch {
    Write-Host "$(Get-Date -Format t)  Upload failed: $($_.Exception.Message)" -ForegroundColor Red
  }
  Start-Sleep -Seconds 30
}

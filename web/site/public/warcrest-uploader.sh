#!/usr/bin/env bash
# Warcrest companion uploader (Mac and Linux).
# Watches Warcrest's saved data and uploads the website export the add-on saves
# when you log out (or /reload). Only sends to the site address you give it.
set -u
CONFIG="$HOME/.warcrest-uploader"
if [ ! -f "$CONFIG" ]; then
  echo "Warcrest uploader: first-time setup"
  read -r -p "Website address [https://www.warcrest-addon.com]: " SITE
  SITE="${SITE:-https://www.warcrest-addon.com}"
  read -r -p "Upload key (from the site's Upload page, starts with wck_): " KEY
  read -r -p "Your World of Warcraft folder [/Applications/World of Warcraft]: " WOW
  WOW="${WOW:-/Applications/World of Warcraft}"
  printf 'SITE=%q\nKEY=%q\nWOW=%q\nLAST=\n' "${SITE%/}" "$KEY" "$WOW" > "$CONFIG"
  chmod 600 "$CONFIG"
fi
# shellcheck disable=SC1090
. "$CONFIG"
# The site moved from app.warcrest-addon.com to www.warcrest-addon.com.
SITE="${SITE/\/\/app.warcrest-addon.com/\/\/www.warcrest-addon.com}"
echo "Watching $WOW for Warcrest exports. Uploads to $SITE. Press Ctrl+C to stop."
while true; do
  FILE=$(find "$WOW" -maxdepth 7 -path "*/SavedVariables/Warcrest.lua" -print0 2>/dev/null | xargs -0 ls -t 2>/dev/null | head -n 1)
  if [ -n "$FILE" ]; then
    STAMP=$(stat -f %m "$FILE" 2>/dev/null || stat -c %Y "$FILE")
    if [ "$STAMP" != "$LAST" ]; then
      CODE=$(grep -o '"WCX1:[A-Za-z0-9+/=]*"' "$FILE" | head -n 1 | tr -d '"')
      if [ -n "$CODE" ]; then
        if OUT=$(printf '%s' "$CODE" | curl -fsSL -X POST "$SITE/api/upload" -H "Authorization: Bearer $KEY" -H "Content-Type: text/plain" --data-binary @-); then
          echo "$(date +%H:%M)  Uploaded: $OUT"
        else
          echo "$(date +%H:%M)  Upload failed."
        fi
      fi
      LAST="$STAMP"
      sed -i.bak "s/^LAST=.*/LAST=$STAMP/" "$CONFIG" && rm -f "$CONFIG.bak"
    fi
  fi
  sleep 30
done

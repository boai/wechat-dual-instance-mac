#!/usr/bin/env bash
# WeChat dual-instance setup for macOS.
# Renames a duplicate WeChat app's Bundle ID so macOS gives it an independent
# sandbox, allowing a second account to log in concurrently with the main one.
#
# Usage:
#   ./setup.sh                # default: /Applications/微信2.app -> com.tencent.xinWeChat2
#   ./setup.sh <app_path> <new_bundle_id> [<new_display_name>]
#
# Re-run safe (idempotent). After a WeChat update overwrites the app, re-run.

set -euo pipefail

APP_PATH="${1:-/Applications/微信2.app}"
NEW_BUNDLE_ID="${2:-com.tencent.xinWeChat2}"
NEW_DISPLAY_NAME="${3:-微信2}"
BACKUP_DIR="${HOME}/tools"
BACKUP_PATH="${BACKUP_DIR}/$(basename "${APP_PATH}").backup"

log() { printf '==> %s\n' "$*"; }
err() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

[ -d "${APP_PATH}" ] || err "App not found: ${APP_PATH}"

if pgrep -f "${APP_PATH}/Contents/MacOS/" >/dev/null 2>&1; then
  err "Target app is running. Quit it first: osascript -e 'quit app \"$(basename "${APP_PATH}" .app)\"'"
fi

CURRENT_ID="$(defaults read "${APP_PATH}/Contents/Info" CFBundleIdentifier 2>/dev/null || echo '')"
log "current bundle id: ${CURRENT_ID:-<none>}"

if [ "${CURRENT_ID}" = "${NEW_BUNDLE_ID}" ]; then
  log "already set to ${NEW_BUNDLE_ID} — checking signature..."
  if codesign -dv "${APP_PATH}" 2>&1 | grep -q "Signature=adhoc"; then
    log "ad-hoc signed already. Nothing to do."
    exit 0
  fi
  log "needs re-sign (probably after a WeChat update overwrote signature)"
fi

log "[1/4] backup -> ${BACKUP_PATH}"
mkdir -p "${BACKUP_DIR}"
if [ -e "${BACKUP_PATH}" ]; then
  log "    backup already exists, skipping"
else
  cp -R "${APP_PATH}" "${BACKUP_PATH}"
  log "    backup done ($(du -sh "${BACKUP_PATH}" | cut -f1))"
fi

log "[2/4] rewrite Info.plist"
plutil -replace CFBundleIdentifier  -string "${NEW_BUNDLE_ID}"  "${APP_PATH}/Contents/Info.plist"
plutil -replace CFBundleDisplayName -string "${NEW_DISPLAY_NAME}" "${APP_PATH}/Contents/Info.plist"
log "    new id: $(defaults read "${APP_PATH}/Contents/Info" CFBundleIdentifier)"
log "    new display: $(defaults read "${APP_PATH}/Contents/Info" CFBundleDisplayName)"

log "[3/4] codesign ad-hoc (--force --deep)"
codesign --force --deep --sign - "${APP_PATH}" 2>&1 | tail -3
codesign -dv "${APP_PATH}" 2>&1 | grep -E 'Identifier|Signature' | sed 's/^/    /'

log "[4/4] clear quarantine xattrs"
xattr -d com.apple.quarantine "${APP_PATH}" 2>/dev/null || true
find "${APP_PATH}" -exec xattr -d com.apple.quarantine {} \; 2>/dev/null || true

log "done. Launch with: open '${APP_PATH}'"
log "Independent sandbox will be at: ~/Library/Containers/${NEW_BUNDLE_ID}"

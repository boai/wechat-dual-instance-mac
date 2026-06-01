---
name: wechat-dual-instance
description: Use when the user wants two WeChat accounts logged in at the same time on macOS, or when a duplicated WeChat app (e.g. /Applications/微信2.app) keeps showing the same account as the main /Applications/WeChat.app — including after a WeChat update breaks the second instance.
---

# WeChat Dual-Instance (macOS)

## Why this exists

Duplicating `WeChat.app` doesn't actually give you two WeChats. Both copies ship with Bundle ID `com.tencent.xinWeChat`, so macOS routes them to the same sandbox at `~/Library/Containers/com.tencent.xinWeChat` — same login session, same data, same account.

Fix: give the second copy a different Bundle ID, re-sign it ad-hoc (signature breaks when Info.plist changes), strip the quarantine attribute. macOS then treats it as a separate app with its own sandbox.

## When to use

- "我想同时登两个微信" / "两个微信怎么同时登录"
- A user has `/Applications/微信2.app` (or any duplicated WeChat copy) but it shows the same account as the main one
- After a WeChat update: the previously-working second instance starts behaving like the main one again (update overwrites Info.plist and signature)

Do NOT use for: making a third+ instance (same script with different bundle id works, but verify the user actually wants that), or for non-WeChat apps (would need different signing considerations).

## How to apply

Run `setup.sh` in this skill directory. Defaults match the user's existing layout (`/Applications/微信2.app` → `com.tencent.xinWeChat2`, backup to `~/tools/微信2.app.backup`).

```bash
bash ~/.claude/skills/wechat-dual-instance/setup.sh
```

For a custom path or bundle id:

```bash
bash ~/.claude/skills/wechat-dual-instance/setup.sh /Applications/WeChat-work.app com.tencent.xinWeChat.work "WeChat Work"
```

The script is idempotent — re-running when state is already correct exits cleanly. After a WeChat update, just re-run.

## What the script does

| Step | Action | Why |
|------|--------|-----|
| 0 | Verify target exists and isn't running | `pgrep` check — codesign/plutil will fail on a running binary |
| 1 | Backup full `.app` bundle to `~/tools/<name>.backup` | Restore = delete app + `cp -R` from backup |
| 2 | `plutil -replace CFBundleIdentifier` + `CFBundleDisplayName` | Gives macOS a new identity → separate sandbox |
| 3 | `codesign --force --deep --sign -` | Ad-hoc re-sign; original Tencent signature is invalid after plist edit |
| 4 | `xattr -d com.apple.quarantine` on all files | Stops Gatekeeper from prompting on first launch |

## After running

- Launch via `open /Applications/微信2.app` (or Finder)
- First launch: if macOS still blocks it, right-click → Open, or `spctl --master-disable` is NOT needed — the xattr strip handles it
- New sandbox lives at `~/Library/Containers/com.tencent.xinWeChat2/`
- Log in with the second account; it persists independently

## Restore

```bash
rm -rf /Applications/微信2.app
cp -R ~/tools/微信2.app.backup /Applications/微信2.app
```

## Known constraints

- Ad-hoc signature is unavoidable — modifying Info.plist invalidates Tencent's signature. WeChat itself doesn't care, but Gatekeeper warns on first launch.
- WeChat auto-update on the renamed app may or may not work; if it breaks, manually replace the app and re-run this script.
- WeChatTweak (防撤回 plugin) only attaches to the bundle id it was built against. If the user has WeChatTweak on the main WeChat, the second instance won't have it unless re-tweaked.
- Apple Silicon only verified (M1 Pro / macOS 26). Intel should work but untested.

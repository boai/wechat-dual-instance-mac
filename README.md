# wechat-dual-instance-mac

macOS 微信双开 skill —— 让两个微信账号在同一台 Mac 上同时登录。

也可作为 [Claude Code](https://docs.claude.com/en/docs/claude-code/overview) 的 skill 使用，对话中说"我想同时登两个微信"即可触发。

## 原理

直接复制一份 `WeChat.app` 是没用的。两个 `.app` 共用同一个 Bundle ID（`com.tencent.xinWeChat`），macOS 把它们指向同一个沙箱 `~/Library/Containers/com.tencent.xinWeChat`，所以登录态、数据、账号全是同一份。

解决办法：

1. 给副本换一个新的 Bundle ID（例如 `com.tencent.xinWeChat2`）
2. 改了 `Info.plist` 之后腾讯原签名会失效，必须用 `codesign` 重新做一份 ad-hoc 签名
3. 清掉 quarantine 扩展属性，免得 Gatekeeper 拦截首次启动

之后 macOS 就会把它当成一个独立的 App，分配独立沙箱，可以独立登录第二个账号。

## 前置条件

| 项 | 要求 |
|---|---|
| 系统 | macOS（Apple Silicon 上已验证 M1 Pro / macOS 26；Intel 理论可用，未测） |
| 已装主微信 | `/Applications/WeChat.app`（从 App Store 或微信官网下载） |
| 副本 App | 已经把主微信复制一份到 `/Applications/微信2.app`（或自定义路径） |
| 命令行工具 | `codesign`、`plutil`、`xattr`、`pgrep`（macOS 自带，无需另装） |
| 权限 | 对 `/Applications/` 有写入权限（首次写入会触发系统授权弹窗，正常允许即可） |
| 微信状态 | 目标副本 App **未在运行**（脚本会检测并报错，需先退出） |

> 复制副本的方法：在 Finder 选中 `WeChat.app` → `⌘C`、`⌘V`，再把得到的"WeChat 副本.app"重命名为"微信2.app"，放到 `/Applications/`。

## 使用方法

### 1. 取得脚本

克隆仓库：

```bash
git clone https://github.com/<your-name>/wechat-dual-instance-mac.git
cd wechat-dual-instance-mac
```

或直接下载 `setup.sh`。

### 2. 执行

**默认场景**（副本路径为 `/Applications/微信2.app`、目标 Bundle ID 为 `com.tencent.xinWeChat2`）：

```bash
bash setup.sh
```

**自定义路径 / Bundle ID / 显示名**：

```bash
bash setup.sh <app_path> <new_bundle_id> [<new_display_name>]

# 例：
bash setup.sh /Applications/WeChat-Work.app com.tencent.xinWeChat.work "WeChat Work"
```

脚本是**幂等**的：

- 状态已正确时直接退出，不重复操作
- 微信更新覆盖了 `Info.plist` / 签名后，**重跑一次** 即可恢复双开

### 3. 启动

```bash
open /Applications/微信2.app
```

或在 Finder / 启动台双击。第一次启动后会在 `~/Library/Containers/com.tencent.xinWeChat2/` 生成独立沙箱，用第二个账号登录即可，登录态会持久化。

## 脚本动作（4 步）

| 步骤 | 动作 | 作用 |
|---|---|---|
| 0 | 检查目标 App 存在且未在运行 | `pgrep` 检测，避免对运行中的二进制做签名 |
| 1 | 备份完整 `.app` 到 `~/tools/<name>.backup` | 出问题可直接 `cp -R` 回滚 |
| 2 | `plutil -replace` 改 `CFBundleIdentifier` 和 `CFBundleDisplayName` | 给 macOS 一个新身份，从而分配独立沙箱 |
| 3 | `codesign --force --deep --sign -` ad-hoc 重签 | 改了 plist 之后原签名失效，必须重签 |
| 4 | `xattr -d com.apple.quarantine` 清扩展属性 | 防止 Gatekeeper 首次启动弹拦截 |

## 还原

```bash
rm -rf /Applications/微信2.app
cp -R ~/tools/微信2.app.backup /Applications/微信2.app
```

## 已知限制

- **签名只能是 ad-hoc**：修改 `Info.plist` 必然让腾讯原签名失效。微信本身不在意，但 Gatekeeper 首次启动会弹一次确认。
- **微信自动更新可能失败**：重命名后的 App 在自更新时可能出错，遇到这种情况就重新下一份 `WeChat.app`、覆盖到副本路径，再跑一次本脚本。
- **WeChatTweak（防撤回插件）只认它构建时绑定的 Bundle ID**：主微信装了 Tweak，第二实例并不会自动有，需要单独针对新 Bundle ID 再 tweak 一次。
- **仅 Apple Silicon 验证过**（M1 Pro / macOS 26）；Intel 机理论可行但未实测。

## 作为 Claude Code skill 使用

把 `SKILL.md` 和 `setup.sh` 放到 `~/.claude/skills/wechat-dual-instance/`：

```bash
mkdir -p ~/.claude/skills/wechat-dual-instance
cp SKILL.md setup.sh ~/.claude/skills/wechat-dual-instance/
chmod +x ~/.claude/skills/wechat-dual-instance/setup.sh
```

之后在 Claude Code 对话中说"我想同时登两个微信"、"两个微信怎么同时登录"等，Claude 会自动调用本 skill。

## License

MIT — 见 [LICENSE](./LICENSE)。

# 用 Agent 部署 MacBoard

这份文档是给 **Claude Code / Codex / Cursor / 其他本地 Agent** 看的。目标是在用户的 Mac 上完成安装和 API 凭据配置。**优先使用 Release DMG：绝大多数用户没有 Xcode，不应该为了安装一个 App 去装 Xcode。**

## 给 Agent 的 Prompt

把下面整段复制给 Agent，按需替换路径即可：

```text
你是一名 macOS 工程师。请在用户本机安装开源项目 MacBoard：
https://github.com/northcity/MacBoard

约束：
1. 不要读取、打印、上传或提交用户的任何 API Key、AccessKey、SecretKey。
2. 不要替用户创建云账号、修改 IAM/RAM 权限或充值；只引导用户去官方控制台操作。
3. 安装 Xcode、使用 sudo、修改系统设置前必须先征得用户同意。
4. 不要把凭据写进文件、Shell 历史、README、Issue 或聊天；只通过 MacBoard 设置保存到 macOS 钥匙串。
5. 每一步都验证结果，失败时给出明确错误和修复建议，不要假装成功。

步骤：
1. 检查 sw_vers，要求 macOS 15+。
2. 优先检查 GitHub Releases 是否提供 MacBoard DMG：
   - 如果有 DMG 且用户没有 Xcode/不想构建：下载最新 DMG，挂载后把 MacBoard.app 复制到 /Applications（或 ~/Applications），不要要求用户安装 Xcode。
   - 如果没有 DMG 或用户明确要源码：检查 xcodebuild -version（Xcode 16+），征得同意后再构建。
3. 源码构建命令：
   xcodebuild -project MacBoard.xcodeproj -scheme MacBoard \
     -configuration Release -derivedDataPath build \
     CODE_SIGN_IDENTITY="-" DEVELOPMENT_TEAM="" build
4. 安装后运行 codesign --verify --deep --strict 校验；启动应用。
5. 告诉用户：关闭主看板后悬浮球仍会保留，⌘⇧B 可显示/隐藏悬浮球。
6. 打开「设置 → API 凭据」，让用户填写自己的：
   - DeepSeek API Key
   - 火山引擎 IAM 子用户 AccessKey ID + Secret Access Key
   - 阿里云 RAM 用户 AccessKey ID + Secret Access Key
   若用户没有，按文档中的控制台路径引导；不要索要主账号密钥。
7. 点击悬浮球刷新，确认显示 3/3；如果某家失败，检查权限、密钥是否配套、网络/代理。
8. 最后汇报：安装路径、签名方式、悬浮球状态、还有哪些服务未配置。
```

## 手动步骤

### 方式 A：安装 Release（推荐，无需 Xcode）

1. 打开 https://github.com/northcity/MacBoard/releases/latest
2. 下载最新的 `MacBoard-*.dmg`
3. 双击打开，把 **MacBoard** 拖进 Applications
4. 首次打开后按下面「配置 API 余额」填写自己的 Key

当前 v1.0.0 直链（随版本更新，建议用 latest 页面）：

```
https://github.com/northcity/MacBoard/releases/download/v1.0.0/MacBoard-1.0.0.dmg
```

如果 `/Applications` 没有写权限，可以拖到 `~/Applications`，或：

```bash
hdiutil attach ~/Downloads/MacBoard-1.0.0.dmg
ditto /Volumes/MacBoard/MacBoard.app ~/Applications/MacBoard.app
hdiutil detach /Volumes/MacBoard
```

Release 版本已 Developer ID 签名并通过 Apple 公证，支持 Apple Silicon 和 Intel，不需要 Xcode。

### 方式 B：从源码构建（需要 Xcode）

#### 1. 环境

```bash
sw_vers
xcodebuild -version
```

要求：

- macOS 15.0+
- Xcode 16+
- 首次运行 Xcode 需要完成一次组件安装

#### 2. 获取源码

```bash
git clone https://github.com/northcity/MacBoard.git
cd MacBoard
```

#### 3. 构建

```bash
xcodebuild \
  -project MacBoard.xcodeproj \
  -scheme MacBoard \
  -configuration Release \
  -derivedDataPath build \
  CODE_SIGN_IDENTITY="-" \
  DEVELOPMENT_TEAM="" \
  build
```

产物：

```
build/Build/Products/Release/MacBoard.app
```

#### 4. 安装

```bash
rm -rf /Applications/MacBoard.app
ditto build/Build/Products/Release/MacBoard.app /Applications/MacBoard.app
codesign --verify --deep --strict /Applications/MacBoard.app
open /Applications/MacBoard.app
```

如果 `/Applications` 没有写权限：

```bash
mkdir -p ~/Applications
rm -rf ~/Applications/MacBoard.app
ditto build/Build/Products/Release/MacBoard.app ~/Applications/MacBoard.app
open ~/Applications/MacBoard.app
```

#### 5. 签名选择

默认是 **ad-hoc 签名**，不需要 Apple Developer 账号，适合本地使用。缺点是每次重新构建签名可能变化，钥匙串可能重新询问。

如果要长期使用，建议用自己的 Developer ID：

```bash
xcodebuild \
  -project MacBoard.xcodeproj \
  -scheme MacBoard \
  -configuration Release \
  -derivedDataPath build \
  CODE_SIGN_IDENTITY="Developer ID Application" \
  DEVELOPMENT_TEAM="你的 Team ID" \
  build
```

签名身份一旦确定，后续尽量保持不变，否则钥匙串 ACL 可能失效。

## 配置 API 余额

所有凭据都只通过应用设置写入 macOS 钥匙串，不会写进仓库。应用只调用只读余额接口。

### DeepSeek

- 控制台：https://platform.deepseek.com/api_keys
- 需要：API Key
- 接口：`/user/balance`

### 火山引擎 / 豆包

需要 **火山引擎 IAM 子用户** 的 AccessKey ID + Secret AccessKey，不是豆包/方舟的模型 API Key。

1. 打开 https://console.volcengine.com/iam/
2. 创建 IAM 用户，只开启「编程访问」
3. 授予 `BillingCenterReadOnlyAccess`，或自定义策略只允许 `billing:QueryBalanceAcct`
4. 在用户详情 →「密钥」创建 AccessKey
5. 把 AK/SK 填入看板设置

注意：

- 方舟模型 Key（`DOUBAO_API_KEY`、`ark-...`）不能查询费用中心余额。
- 不要使用主账号密钥。
- 权限刚授予时可能需要等几分钟生效。

### 阿里云 / 百炼

需要 **阿里云 RAM 用户** 的 AccessKey ID + Secret AccessKey，不是百炼/DashScope 的模型 API Key。

1. 打开 https://ram.console.aliyun.com/
2. 创建 RAM 用户，只开启编程访问
3. 授予 BSS OpenAPI 的 `bss:DescribeAcccount` 只读权限（官方 Action 名就是这个拼写，对应 QueryAccountBalance 接口）
4. 创建 AccessKey
5. 把 AK/SK 填入看板设置

注意：

- 百炼按量调用从阿里云账户余额扣费，所以显示的是阿里云账户可用额度。
- 不要使用主账号密钥。

### 悬浮球

- 默认显示在屏幕右下角，始终置顶，可拖动。
- 点击展开三家余额；窗口按钮打开看板；齿轮打开设置。
- `⌘⇧B` 或设置 → 通用 → 窗口 可以显示/隐藏。
- 关闭主看板窗口不会退出应用，悬浮球会继续刷新额度。

## 验证清单

```bash
# 应用是否存在、签名是否完整
codesign --verify --deep --strict /Applications/MacBoard.app

# 是否在运行
pgrep -fl MacBoard
```

应用内检查：

- 主看板窗口能打开，CPU/GPU/内存/磁盘/网络有数据
- 悬浮球显示「3 项」或「未配置」
- 设置 → API 凭据 中保存后，点悬浮球刷新，对应服务显示余额
- 内存/网络「明细」能展开；收起后不再持续采样

## 常见问题

### 第一次读取凭据时提示钥匙串授权

签名变化导致旧 ACL 失效。输入登录密码并允许；或删除旧条目后重新在设置里保存。长期使用请固定 Developer ID 签名。

### 启动后没有主窗口

macOS 恢复了上次的窗口状态。点击悬浮球里的窗口按钮，或在 Dock 上再次点击图标，或使用菜单「文件 → 新看板窗口」。

### 火山引擎提示凭据无效/无权限

检查：

- AK 和 SK 是否配套
- 是否是 IAM 子用户，而不是方舟模型 Key
- 是否授予 `billing:QueryBalanceAcct` 所对应的费用中心只读权限
- 权限是否已经生效

### 阿里云提示无权限

检查 RAM 用户是否拥有 `bss:DescribeAcccount`（对应 QueryAccountBalance 接口）；只给 OSS 或模型调用权限不够。

### 悬浮球/看板数据不更新

检查系统代理、VPN、DNS；额度默认每 5 分钟刷新，也可以在悬浮球或看板里手动刷新。系统指标在窗口可见时每 2 秒采样。

## 卸载

```bash
# 退出应用
osascript -e 'tell application "MacBoard" to quit' 2>/dev/null || true

# 删除应用
rm -rf /Applications/MacBoard.app

# 删除钥匙串中的凭据
security delete-generic-password -s com.chenxi.macboard -a deepseek.api-key 2>/dev/null || true
security delete-generic-password -s com.chenxi.macboard -a volcengine.access-key 2>/dev/null || true
security delete-generic-password -s com.chenxi.macboard -a volcengine.secret-key 2>/dev/null || true
security delete-generic-password -s com.chenxi.macboard -a aliyun.access-key 2>/dev/null || true
security delete-generic-password -s com.chenxi.macboard -a aliyun.secret-key 2>/dev/null || true

# 可选：删除偏好和窗口状态
defaults delete com.chenxi.macboard 2>/dev/null || true
rm -rf ~/Library/Saved\ Application\ State/com.chenxi.macboard.savedState
```

## 安全提醒

- 仓库里没有任何真实凭据；不要提交 `.env`、导出的 CSV、截图或日志。
- 建议使用最小权限的只读子用户。
- 如果凭据曾经出现在截图、聊天或提交中，立即去云平台轮换。
- 应用未启用 App Sandbox，因为它需要读取系统指标；不要从不可信来源下载改过的构建。

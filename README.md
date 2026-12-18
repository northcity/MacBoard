![MacBoard — 系统监控与 AI 余额一览](Docs/cover.png)

# MacBoard · macOS 看板

一个原生 SwiftUI 的 macOS 状态看板：CPU、GPU、内存、磁盘、网络、电池、进程，以及 DeepSeek、火山引擎、阿里百炼的 API 余额。

[![GitHub stars](https://img.shields.io/github/stars/northcity/MacBoard?style=social)](https://github.com/northcity/MacBoard/stargazers)
[![Release](https://img.shields.io/github/v/release/northcity/MacBoard)](https://github.com/northcity/MacBoard/releases/latest)

> 如果这个项目对你有帮助，欢迎在 GitHub 点个 ⭐ Star，或分享给需要的朋友。

![dashboard](Docs/dashboard.png)

> 实际界面截图：主机名已脱敏，API 卡片为未配置状态。实际余额会在你自己的钥匙串凭据配置后显示。

## 下载安装

不想装 Xcode？直接到 [Releases](https://github.com/northcity/MacBoard/releases/latest) 下载最新 DMG：

1. 打开 DMG，把 **MacBoard** 拖进 Applications
2. 首次启动会显示看板，悬浮球默认开启
3. 打开「设置 → API 凭据」，填入自己的 Key

- 支持 macOS 15.0+
- Universal 二进制（Apple Silicon + Intel）
- 已用 Developer ID 签名并通过 Apple 公证
- 安装包不包含任何 API Key

## 环境要求

- **直接安装**：macOS 15.0 或更高，无需 Xcode
- **源码构建**：macOS 15.0 或更高 + Xcode 16 或更高
- 可选：Apple Developer 账号（仅分发给别人或长期固定签名时需要）

## 功能

- **CPU**：总占用、用户/系统占比、每核心占用、负载均值、P/E 核心区分
- **GPU**：设备利用率、渲染器/Tiler、显存占用与分配
- **内存**：已用/总量、活跃、压缩、交换空间、内存压力；可展开按应用查看内存占用，并退出占用较高的应用（二次确认）
- **磁盘**：APFS 卷容量、读写实时速率、读写历史曲线
- **网络**：主接口、IP、上下行实时速率与累计流量；可展开按应用查看 TCP/UDP 流量
- **电源与温度**：电量、充电状态、循环次数、健康度、电池温度、热压力
- **进程**：CPU 占用 Top 6，附进程内存（phys_footprint）
- **API 余额**：
  - DeepSeek：账户总余额、赠送余额、充值余额
  - 火山引擎：账户可用余额、现金余额、信控额度、欠费
  - 阿里百炼：阿里云账户可用额度、现金余额、信控额度
- **API 余额悬浮球**：始终置顶的小球，显示已配置服务的余额合计；点开可看三家明细、刷新、去配置或打开看板

所有系统指标都在本机采样，不上传。API 凭据只保存在 macOS 钥匙串。

应用未启用 App Sandbox，因为读取 IOKit、进程列表和 `nettop` 需要系统级访问。因此它不适合直接上架 Mac App Store。

> Release 提供已签名、公证的 DMG；如果你想自己构建，见下一节。

## 从源码构建（可选）

```bash
git clone https://github.com/northcity/MacBoard.git
cd MacBoard

xcodebuild \
  -project MacBoard.xcodeproj \
  -scheme MacBoard \
  -configuration Release \
  -derivedDataPath build \
  CODE_SIGN_IDENTITY="-" \
  DEVELOPMENT_TEAM="" \
  build

ditto build/Build/Products/Release/MacBoard.app /Applications/MacBoard.app
open /Applications/MacBoard.app
```

如果 `/Applications` 没有写权限，可以装到用户目录：

```bash
mkdir -p ~/Applications
ditto build/Build/Products/Release/MacBoard.app ~/Applications/MacBoard.app
open ~/Applications/MacBoard.app
```

默认使用 ad-hoc 签名，适合本地运行。如果你希望钥匙串授权稳定、或要分发给别人，请用自己的 Developer ID 重新签名：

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

签名身份变化后，第一次读取钥匙串里的旧凭据可能会要求重新授权；在设置里重新保存一次即可。

## 使用悬浮球

启动后会显示主看板，悬浮球默认开启。关闭主看板窗口后，应用会留在后台，悬浮球继续显示。

- 点击悬浮球：展开三家 API 余额明细
- 拖动悬浮球：移动位置，应用会记住
- `⌘⇧B`：显示/隐藏悬浮球
- 悬浮球里的窗口按钮：重新打开主看板
- 设置 → 通用 → 窗口：也可以关闭悬浮球

## 让 Agent 帮你部署

仓库里附带了面向 AI Agent 的部署说明：

[Docs/DEPLOY_WITH_AGENT.md](Docs/DEPLOY_WITH_AGENT.md)

把文档里的 prompt 交给 Claude Code、Codex、Cursor 等 agent，它就能按步骤检查环境、构建、安装，并引导你配置自己的 API 凭据。

## 配置 API 余额

打开应用 →「设置（⌘,）→ API 凭据」，分别填写。

> 不要把 API Key、AccessKey、SecretKey 写进代码、README、Issue、截图或提交记录。每张卡片只查询余额，不会发起模型调用、充值或修改云资源。

### DeepSeek

在 [DeepSeek API Keys](https://platform.deepseek.com/api_keys) 创建 API Key。接口为官方 `/user/balance`，只读取账户余额。

### 火山引擎 / 豆包

需要 **火山引擎 IAM 子用户的 AccessKey ID + Secret Access Key**，不是豆包/方舟的模型 API Key。

1. 登录 [火山引擎访问控制](https://console.volcengine.com/iam/)
2. 创建 IAM 子用户，只开启「编程访问」
3. 授予系统策略 `BillingCenterReadOnlyAccess`，或自定义策略只允许 `billing:QueryBalanceAcct`
4. 在用户的「密钥」页创建 Access Key
5. 填入看板设置

官方接口：[QueryBalanceAcct](https://www.volcengine.com/docs/6269/1223898)。方舟模型 Key（`DOUBAO_API_KEY`、`ark-...`）不能查询费用中心余额。

### 阿里百炼

需要 **阿里云 RAM 用户的 AccessKey ID + Secret AccessKey**，不是百炼/DashScope 的模型 API Key。

1. 登录 [阿里云 RAM 访问控制](https://ram.console.aliyun.com/)
2. 创建 RAM 用户，只开启编程访问
3. 授予 BSS OpenAPI 的 `bss:DescribeAcccount` 只读权限（官方 Action 名就是这个拼写，对应 `QueryAccountBalance` 接口）
4. 创建 AccessKey 并填入看板设置

百炼按量调用从阿里云账户余额扣减，所以看板展示的是**阿里云账户可用额度**，不是某个模型的免费 Token 余量。

## 额度口径与限制

| 服务 | 展示内容 | 说明 |
|---|---|---|
| DeepSeek | 账户余额 | 官方 `/user/balance` 接口 |
| 火山引擎 | 账户可用余额 | 费用中心 `QueryBalanceAcct` 接口 |
| 阿里百炼 | 阿里云账户可用额度 | BSS `QueryAccountBalance` 接口 |

- 火山方舟的免费资源包/免费 Token 额度需要另外的接口，当前版本优先展示账户余额。
- 百炼的免费 Token 额度目前没有公开 API，因此没有纳入自动查询。
- 查询走官方只读接口，默认每 5 分钟刷新，可在设置中改为 1～60 分钟。
- 网络失败、凭据错误、权限不足都会在对应卡片中显示原因，可单独重试。

## 资源占用

- 看板窗口可见时，系统指标每 2 秒采样一次；窗口关闭、最小化或被完全遮挡时自动暂停。
- 系统采样在后台串行队列执行，不阻塞主线程，刷新时不会卡住界面。
- 状态按 CPU/GPU/内存/磁盘/网络/进程拆分，只重绘数据发生变化的卡片；额度卡片不会跟随系统采样重绘。
- 图表用 Canvas 直接绘制，不做每秒补间动画，也不使用大范围阴影，减少常驻重绘和图层内存。
- 内存和网络的应用明细只在展开时采集；收起后停止 `nettop` 与进程聚合。
- 悬浮球只读取 API 余额，不触发系统指标采样；额度默认每 5 分钟刷新。
- 只开悬浮球、关闭主看板时，CPU 占用接近于零。

## 数据与隐私

- 系统指标：CPU/GPU/内存/磁盘/网络/电池/进程全部在本机通过 IOKit、Mach、libproc 读取。
- 应用明细：内存按进程 `phys_footprint` 聚合；网络流量通过 macOS 自带的 `nettop` 读取 TCP/UDP 计数，均在本机完成。
- 凭据：只写入 macOS 钥匙串（service `com.chenxi.macboard`），不写入代码、日志或配置文件。
- 网络：只访问 `api.deepseek.com`、`billing.volcengineapi.com`、`business.aliyuncs.com` 三个接口。
- 无埋点、无遥测、无上传。

## 项目结构

```
MacBoard/
├── App/                  # AppModel、AppDelegate
├── Design/               # 色彩、字体、格式化
├── Models/               # 系统快照、额度、设置
├── Services/
│   ├── FloatingBall/     # 悬浮球窗口控制
│   ├── SystemMetrics/    # CPU/GPU/内存/磁盘/网络/电池/进程采集
│   ├── Quota/            # 三家额度 Provider 与签名
│   └── Security/         # 钥匙串
├── Views/                # 看板、卡片、图表、设置、悬浮球
└── Assets.xcassets       # App 图标
```

## 常见问题

**重新编译后第一次读取凭据时弹出钥匙串授权？**

ad-hoc 签名每次编译都可能变化，旧凭据的 ACL 可能不再匹配。使用固定的 Developer ID 签名可以避免频繁提示；也可以在钥匙串中删除旧条目，然后在设置里重新保存。

**查询超时？**

默认超时 20 秒。检查系统代理、DNS 或 VPN；账单类接口偶尔会较慢。每张卡片都可以单独重试。

**启动后只看到悬浮球，没有看板窗口？**

macOS 会恢复上次的窗口状态。点击悬浮球里的窗口按钮，或在 Dock 上再次点击看板图标，或从菜单「文件 → 新看板窗口」打开看板。

**悬浮球怎么关掉？**

按 `⌘⇧B`，或打开「设置 → 通用 → 窗口」，关闭「显示 API 余额悬浮球」。

**为什么悬浮球显示「未配置」？**

悬浮球只显示已在钥匙串中配置的服务。到「设置 → API 凭据」填入 Key 后，点悬浮球上的刷新即可。

**为什么找不到菜单栏图标？**

当前版本以窗口看板为主，没有注册菜单栏图标。需要快速查看时，可以点击 Dock 图标或使用 ⌘Tab 切回窗口。

**系统指标和活动监视器不完全一致？**

内存「已用」按 active + wired + compressed 计算；应用明细中的单应用内存使用 `phys_footprint`，与活动监视器接近。两者口径不同，所以单应用之和不会精确等于总已用。磁盘容量取 APFS 根卷的 `volumeAvailableCapacityForImportantUsage`。

## 安全

- 仓库不包含任何 API Key、AccessKey、SecretKey 或账号凭据。
- 如果发现凭据泄露，请立即在对应云平台轮换，并检查钥匙串和本地配置文件。
- 安全问题的报告方式见 [SECURITY.md](SECURITY.md)。

## 支持项目

如果 MacBoard 对你有帮助：

- 在 GitHub 点一个 ⭐ Star：[northcity/MacBoard](https://github.com/northcity/MacBoard/stargazers)
- 分享给需要的朋友
- 通过 Issue 反馈问题，或提交 PR

## 许可证

MIT License，详见 [LICENSE](LICENSE)。

由 [northcity](https://github.com/northcity) 维护。

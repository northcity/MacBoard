# Security Policy

## 报告安全问题

请不要在公开 Issue 中粘贴任何 API Key、AccessKey、SecretKey、账号 ID 或完整报错响应中的敏感信息。

优先使用 GitHub 的 **Private vulnerability reporting**（仓库 Security 页面）提交安全问题。如果该入口不可用，请通过 GitHub 联系 [@northcity](https://github.com/northcity)。

## 凭据处理

- MacBoard **不会** 在仓库、日志或配置文件中保存 API 凭据。
- 凭据只通过系统设置写入 macOS 钥匙串，service 为 `com.chenxi.macboard`。
- 应用只调用各家的只读余额接口，不会发起模型调用、充值或修改云资源。
- 建议使用专用 IAM/RAM 子用户和最小只读权限：
  - 火山引擎：`BillingCenterReadOnlyAccess`，或自定义 `billing:QueryBalanceAcct`
  - 阿里云：`bss:DescribeAcccount`（对应 QueryAccountBalance 接口）
  - DeepSeek：仅余额查询的 API Key
- 不要使用主账号密钥，也不要把方舟/百炼的模型 API Key 当作云账户 AK/SK 使用。

## 如果凭据泄露

1. 立即在对应云平台禁用并轮换 AccessKey / API Key。
2. 检查本地钥匙串、Shell 历史、日志和代码仓库是否还有其他副本。
3. 如果泄露发生在 GitHub，请清理提交历史并联系 GitHub Support；仅删除文件并不能从历史中移除。

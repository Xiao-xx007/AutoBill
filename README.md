# AutoBill

自用的 iOS / iPadOS 记账 App（iOS 17+）。目标：在支付成功页长按 Action Button，自动截屏识别并记入「待补全」，之后再补全详情。

- 全部数据只存本机，App 不联网，没有统计 SDK 和广告。
- 仓库中的测试数据全部是编造的合成数据。

**当前进度：M1。可以手动记账、补全、备份；统计、截图识别和账单导入还没做。**

## 仓库结构

| 路径 | 内容 |
| --- | --- |
| `Packages/AutoBillCore/` | 纯逻辑 Swift Package，只依赖 Foundation，可在 Linux 上测试 |
| `AutoBill/` | App 目标（SwiftUI、SwiftData） |
| `AutoBillTests/`、`AutoBillUITests/` | 模拟器测试，不会打进 ipa |
| `project.yml` | XcodeGen 工程定义，`.xcodeproj` 由它生成，不提交 |
| `.github/workflows/` | `core-tests`：每次 push 跑单测；`build-ipa`：手动或推送 `v*` 标签时构建；`app-tests`：手动触发，在模拟器上跑主要流程并截图 |

## 获取安装包

1. 打开仓库的 Actions → `build-ipa` → Run workflow。
2. 构建完成后，在该次运行页面底部下载 `AutoBill-ipa`（保留 7 天）。
3. 下载到的是 zip，解压得到 `AutoBill.ipa`。它**未签名**，需要侧载工具签名后才能安装。

## 侧载（Windows，免费 Apple ID）

1. 安装 [Sideloadly](https://sideloadly.io/) 或 [AltStore](https://altstore.io/)，并按其说明装好 iTunes / iCloud。
2. 用数据线连接 iPhone 或 iPad，在设备上选择「信任」。
3. 在工具中选择 `AutoBill.ipa`，用自己的 Apple ID 签名安装。
4. 在设备的 设置 → 隐私与安全性 → 开发者模式 中打开开发者模式并重启。
5. 在 设置 → 通用 → VPN 与设备管理 中信任自己的 Apple ID。

免费 Apple ID 的签名 **7 天后过期**，过期后 App 打不开。请每周用同一个 Apple ID、同样的 Bundle ID 重新安装覆盖，**不要先删除 App**：删除 App 会同时删除全部数据。

## 数据备份（重要）

没有 iCloud，数据只在这台设备上。请定期备份，**每次重新安装前也备份一次**：

1. 设置 → 导出 JSON 备份，在分享面板里存到「文件」、隔空投送或发到电脑。
2. 需要恢复时：设置 → 从 JSON 恢复，选择备份文件。同一笔账目以备份为准，本机多出来的账目会保留。

CSV 只用于在 Excel 里查看，不能恢复。备份文件没有加密，请妥善保管，不要提交到仓库。

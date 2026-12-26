# WheelBeat — 配置清单与能力说明

## 一、需要你手动完成的配置（按优先级）

### 1. App Store Connect 商品与提交（必须）
1. 在 App Store Connect 创建 App 记录：名称 `WheelBeat`，Bundle ID `com.zzoutuo.WheelBeat`，主分类 Music，次分类 Utilities，价格免费。
2. 创建自动续订订阅组 `WheelBeat Pro`，并在组内创建两个商品（均为 7 天免费试用）：
   - `com.zzoutuo.WheelBeat.pro.monthly` — $2.99 / 月
   - `com.zzoutuo.WheelBeat.pro.annual` — $14.99 / 年
3. 把 `keytext.md` 中的多语言名称、副标题、关键词、描述、推广文本粘贴到各语言商店页；隐私政策/条款/支持链接使用：
   - 隐私政策：https://asunnyboy861.github.io/WheelBeat/privacy.html
   - 使用条款：https://asunnyboy861.github.io/WheelBeat/terms.html
   - 支持页面：https://asunnyboy861.github.io/WheelBeat/support.html
4. 上传截图（用户自理或另行委托）。

### 2. 真机签名与 App Groups（一次性，自动完成）
当前 `project.yml` 已写入 DEVELOPMENT_TEAM `JP4TN5PTS3`。由于 App Group `group.com.zzoutuo.WheelBeat` 为新能力，首次真机构建需在 Xcode 登录 Apple ID 后执行一次：
```bash
xcodebuild -project WheelBeat.xcodeproj -scheme WheelBeat -destination 'generic/platform=iOS' -allowProvisioningUpdates build
```
Xcode 会自动在开发者后台注册 App Group 并重生描述文件。模拟器构建与全部功能不受影响。

### 3. StoreKit 沙盒购买验证（建议）
无头模拟器的 StoreKit 测试店面不可用（XcodeTest storefront error），因此在本机通过 Xcode 打开工程：
- Scheme → Run → Options → StoreKit Configuration 已指向 `WheelBeat.storekit`
- 运行 App → Settings → Upgrade to WheelBeat Pro → 选择年付/月付 → 系统模拟购买 → 验证解锁 Pro、恢复购买、清空交易后失效
或使用 App Store Connect Sandbox 测试账号在真机验证。

### 4. App Store 下载链接占位
`docs/index.html` 中 App Store 按钮暂用占位链接 `https://apps.apple.com/app/id6843000001`；拿到真实 App Store ID 后替换并重新推送。

## 二、已经自动配置完成的能力与服务

| 能力 / 服务 | 状态 | 说明 |
|---|---|---|
| Bundle ID | ✅ | `com.zzoutuo.WheelBeat`（子 target `com.zzoutuo.WheelBeat.Widgets`） |
| 最低系统 | ✅ | iOS 17.0 部署目标；iOS 26 Foundation Models 通过 `#available` 渐进启用 |
| 后台音频 | ✅ | Info.plist `UIBackgroundModes: audio` |
| 文件共享 / 文档类型 | ✅ | `UIFileSharingEnabled`、`LSSupportsOpeningDocumentsInPlace`、`CFBundleDocumentTypes`（mp3/m4a/flac/wav/aiff/audio） |
| 照片与相机权限说明 | ✅ | `NSPhotoLibraryUsageDescription`、`NSCameraUsageDescription`（含本地化 `InfoPlist.xcstrings`） |
| 出口合规 | ✅ | `ITSAppUsesNonExemptEncryption: false` |
| Live Activities + Widget | ✅ | Widget Extension target `WheelBeatWidgets`，App Group `group.com.zzoutuo.WheelBeat`，`NSSupportsLiveActivities: true` |
| 隐私清单 | ✅ | `PrivacyInfo.xcprivacy`（App + Widget），无跟踪；声明 UserDefaults / FileTimestamp / DiskSpace |
| 图标 | ✅ | Agnes Image 2.1 Flash 生成原创轮盘+播放三角图标，1024×1024 RGB 无 alpha |
| 本地化 | ✅ | `Localizable.xcstrings`（525 键 × 8 语言：en, zh-Hans, ja, ko, de, fr, es, pt-BR）+ `InfoPlist.xcstrings`；产物含 8 个 `.lproj` |
| 反馈后端 | ✅ | `https://msg.calcs.top/api/feedback`（来自 skill `.env` FEEDBACK_BACKEND_URL），已 curl + UI 测试双验证；联系人页遵循 COMPLIANCE-CS：7 个主题磁贴 + SF Symbols、默认 General、Other 才显示自定义输入、姓名/邮箱/留言必填、邮箱校验、字数计数、键盘 Done 按钮、成功/错误提示、隐私微文案 |
| GLM 云 AI | ✅ | Worker `https://cramjam-api.calcs.top`（备用 workers.dev），`appId=wheelbeat`，白名单绑定 `com.zzoutuo.WheelBeat`；E2E 200/400/401/405 通过；`GLMProxySecret.txt` 已本地创建并加入 `.gitignore`，Release 通过 `EXCLUDED_SOURCE_FILE_NAMES` 排除 |
| StoreKit 2 | ✅ | `PurchaseManager` 使用 `Transaction.currentEntitlement(for:)` 单商品检查 + `Transaction.updates` 监听 + 恢复购买；Paywall 包含价格/周期/试用/自动续订披露/隐私/条款/恢复购买/Not now；`WheelBeat.storekit` 配置已通过单元测试校验（ID/价格/7 天试用与代码一致） |
| 无广告 / 无跟踪 / 无账号 | ✅ | 无第三方 SDK、无 ATT、无分析 SDK |
| 本地化文案审核 | ✅ | 人工覆盖 160+ 条高优先文案；关键界面中文截图核验（首页、播放页、Loop Studio、AI Lab、设置、付费墙） |
| GitHub 仓库 | ✅ | https://github.com/asunnyboy861/WheelBeat |
| 政策页面（GitHub Pages） | ✅ | https://asunnyboy861.github.io/WheelBeat/ （index / support / privacy / terms 均 200） |

## 三、不需要配置的能力
- iCloud / CloudKit（v1 不启用；Pro 的 iCloud 同步未在本次功能中承诺，价格表未列出）
- Apple Watch
- 推送通知
- HealthKit
- 定位 / Siri
- Private Cloud Compute managed entitlement（需 Apple 审批；代码运行期检测，不可用时自动走 GLM/BYO/本地规则）

## 四、验证记录（本机已执行）
- `xcodegen generate` ✅
- 模拟器 Debug 构建：`** BUILD SUCCEEDED **`（iPhone 17，iOS 27 模拟器）
- 单元测试：20 项，0 失败，1 项跳过（19 通过 + 1 跳过）（无头模拟器 StoreKit 测试店面不可用；配置一致性测试通过）
- UI 测试：Demo 播放 + A-B 循环、Loop Studio、12 套皮肤切换、AI 同意 + 本地修复、设置与联系支持、付费墙条款链接、反馈表单提交、中文界面截图 —— 全部通过
- 真机签名验证：⏳ 延迟到用户在 Xcode 登录后执行上面第 2 步命令

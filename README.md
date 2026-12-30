# Box Ring (iOS)

> 极简、免费、无广告、100% 原生 **iOS (SwiftUI)** 专业拳击与格斗回合计时器。  
> Minimalist, free, ad-free, 100% native iOS (SwiftUI) Boxing & Combat Sports Round Timer.

![Ready Home](./docs/design-reference/screens/01-ready-home.png)

## 产品定位与核心原则
- **0 门槛开练**：零登录、零广告、零订阅墙、100% 本地离线运行（App Store 隐私标签 `Data Not Collected`）。
- **审美观与 UE 降维打击**：柔光磨砂（Tactile Frosted Soft-UI）× 漆黑光泽主按钮 × 120Hz 物理弹簧动效 × CoreHaptics 线性马达触感编排。
- **拳馆级声学引擎**：真实拳台铜铃 / 10 秒木棒敲击 + **独立提示音音量** + **Smart Ducking 智能压低并强制恢复**（绝不暂停或卡死用户的 Spotify / Apple Music）。
- **系统级锁屏体验**：单调时钟零漂移计时 + **ActivityKit 灵动岛 / Live Activities** + **AppIntents 锁屏直控**。

## 完整研发文档导航（Build-Ready Specs）

开始编码前，请按顺序完整阅读以下定版文档（全部视觉、状态机、弹簧参数、声学与边界条件均已锁死，可直接按文档 1:1 落地）：

| 文档 | 内容说明 |
| :--- | :--- |
| [docs/01-PRD.md](./docs/01-PRD.md) | **v1.0 产品需求文档**：产品红线、7 屏信息架构、6 态回合状态机、边界条件、5 套默认预设、单回合编排、8 语言格斗术语表与 QA 验收清单 |
| [docs/02-DESIGN-SYSTEM.md](./docs/02-DESIGN-SYSTEM.md) | **视觉设计规范**：1:1 Stitch 柔光磨砂色板、五态情绪光雾、漆黑光泽按钮参数、字体/圆角/阴影规范及 7 屏布局终版校准 |
| [docs/03-MOTION-AND-INTERACTION.md](./docs/03-MOTION-AND-INTERACTION.md) | **UE 动效、手势与声学触感规范**：7 大核心动效参数、底栏单一快入慢出弹簧收缩、双功能暂停键（135ms 死区 + 800ms 状态色充能）、Smart Ducking 状态机与 Haptics 映射 |
| [docs/04-ARCHITECTURE-IOS.md](./docs/04-ARCHITECTURE-IOS.md) | **iOS 原生实现架构蓝图**：SwiftUI 模块目录、单调时钟零漂移引擎、`AVAudioEngine` 混音、灵动岛 Live Activity + AppIntents 及 App Store 上架检查清单 |
| [docs/tokens/design-tokens.json](./docs/tokens/design-tokens.json) | **共享设计 & 动效 Tokens（JSON）**：双端统一颜色、尺寸、弹簧物理参数、选项刻度与内置预设数据 |
| [docs/design-reference/motion-lab.html](./docs/design-reference/motion-lab.html) | **1:1 交互动效实验室**：在本地浏览器直接打开，支持 `0.5× / 0.25×` 慢放逐帧对照全部动效与手感 |
| [docs/design-reference/screens/](./docs/design-reference/screens/) | **Stitch 7 屏视觉基准图**：7 个核心画面的高清参考截图 |

## 本地构建与运行（Build & Run）

需要 macOS 15+ 与 Xcode 16+（支持 iOS 17.0+、ActivityKit 灵动岛与 CoreHaptics）：

```bash
brew install xcodegen && xcodegen generate && open BoxRing.xcodeproj
```

命令行运行单元测试（iOS Simulator）：

```bash
xcodebuild -project BoxRing.xcodeproj -scheme BoxRing -destination 'platform=iOS Simulator,name=iPhone 16' test
```

## 关联仓库
- **Android 原生版（Jetpack Compose）**：https://github.com/yuqi-builder/box-ring-android

## 当前进度
- [x] 全球竞品调研与核心痛点梳理
- [x] 7 屏柔光磨砂视觉定稿与可交互 UE 动效实验室定版
- [x] 产品、设计、动效与 iOS 原生架构规范归档
- [x] iOS SwiftUI 原生工程落地（7 屏 UI + 单调时钟状态机 + Smart Ducking 声学引擎 + CoreHaptics + Live Activity & AppIntents + 8 语言本地化 + 单元测试）
- [ ] 真机 120Hz 调优与 App Store 全球 8 语言上架发布

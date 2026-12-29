# Box Ring — iOS 原生实现架构蓝图（SwiftUI）

> **目标平台**：iOS 17.0+（Swift 6 / Xcode 16+ / ProMotion 120Hz 原生渲染）  
> **配套规范**：先完整阅读 [01-PRD.md](./01-PRD.md)、[02-DESIGN-SYSTEM.md](./02-DESIGN-SYSTEM.md)、[03-MOTION-AND-INTERACTION.md](./03-MOTION-AND-INTERACTION.md) 及 [tokens/design-tokens.json](./tokens/design-tokens.json)。

---

## 1. 建议工程与目录结构

采用单一 Xcode Workspace / Project + **Widget Extension（ActivityKit Live Activities）** 双 Target 结构，零第三方依赖：

```text
BoxRing/
├── App/
│   ├── BoxRingApp.swift                  # 入口、ScenePhase 监听、屏幕常亮绑定
│   └── AppContainer.swift                # 依赖注入（TimerEngine, AudioEngine, Haptics, Store）
├── Domain/
│   ├── Models/
│   │   ├── BoutPhase.swift               # ready / prep / work / final / rest / complete
│   │   ├── RoundConfig.swift             # id, workSeconds, restSeconds, tag, dotHex
│   │   ├── TrainingPreset.swift          # id, name, dotHex, rounds, work, rest, customPlan
│   │   └── AppSettings.swift             # prep, alertVolume, soundStyle, ducking, silentBypass, warnSec, gloveMode
│   └── Engine/
│       └── BoutTimerEngine.swift         # @Observable + 单调时钟绝对时间差引擎 + 完整状态机
├── Services/
│   ├── Audio/
│   │   ├── AcousticEngine.swift          # AVAudioEngine + AVAudioPlayerNode 预加载无损采样 + 独立增益
│   │   └── AudioSessionManager.swift     # .mixWithOthers / 短窗 .duckOthers 强制释放 / 来电中断自愈
│   ├── Haptics/
│   │   └── HapticsEngine.swift           # CoreHaptics (CHHapticEngine) + UIFeedbackGenerator 降级
│   ├── LiveActivity/
│   │   └── BoutLiveActivityManager.swift # ActivityKit 创建/更新/结束 + AppIntent 共享状态
│   └── Persistence/
│       └── LocalConfigStore.swift        # App Group UserDefaults / JSON FileManager（供 Widget 共享）
├── DesignSystem/
│   ├── RingTokens.swift                  # 与 docs/tokens/design-tokens.json 1:1 映射
│   ├── FrostedMaterials.swift            # 柔光磨砂卡片、内高光 1px 描边、漆黑光泽按钮样式
│   ├── AmbientMistBackground.swift       # 4 态呼吸光雾球 + 560ms Crossfade
│   └── ShockwaveOverlay.swift            # 铜铃玻璃冲击波 View + 卡片后坐力修饰器
├── Features/
│   ├── Stage/
│   │   ├── MainStageView.swift           # 一镜到底共享主舞台（Ready ↔ Active 单一容器）
│   │   ├── TopBarView.swift              # Preset 胶囊 + 唯一设置按钮 ↔ 居中 R01/06 胶囊
│   │   ├── HeroTimerCardView.swift       # 主计时卡、左上角阶段徽章、静态等宽 MM:SS、斜纹进度条、NEXT 预告
│   │   ├── BottomDockView.swift          # 单一快入慢出弹簧向下收缩底栏（132pt → 70pt）
│   │   └── DualActionPauseButton.swift   # 135ms 死区短按暂停 + 800ms 状态色描边环/底色长按结束
│   ├── WheelPicker/
│   │   └── DecoupledWheelSheet.swift     # 解耦单列滚轮 + 底层景深模糊缩放联动
│   ├── Settings/
│   │   └── SettingsDrawerView.swift      # 全屏抽屉设置页（5 模块卡片）
│   └── PerRound/
│       └── PerRoundPlanView.swift        # 单回合差异化编排（45ms 交错进场 + 拖拽排序）
├── Resources/
│   ├── Audio/                            # bell.wav, buzzer.wav, clapper.wav, tick.wav
│   ├── Fonts/                            # RedHatMono-SemiBold.ttf（可选，或 SF Mono）
│   └── Localizable.xcstrings             # 8 语言 String Catalog
└── BoxRingWidgets/                       # Widget Extension Target
    ├── BoutActivityAttributes.swift      # ActivityAttributes（主 App 与 Extension 共享）
    ├── BoutLiveActivityWidget.swift      # 灵动岛 Compact / Minimal / Expanded + 锁屏卡片
    └── BoutControlIntents.swift          # PauseResumeIntent / SkipPhaseIntent（iOS 17+ 锁屏直控）
```

---

## 2. 关键原生模块实现要点（Implementation Blueprint）

### 2.1 单调时钟零漂移计时引擎（`BoutTimerEngine`）
- **绝对禁止**用 `Timer.publish` 每次减 `0.1s` 累计倒计时。
- 使用 `ContinuousClock.Instant`（或 `ProcessInfo.processInfo.systemUptime`）：
  - 进入任意阶段时锚定：`phaseEndUptime = ProcessInfo.processInfo.systemUptime + Double(durationMs) / 1000.0`。
  - 渲染刷新通过 `TimelineView(.animation(minimumInterval: 1.0/60.0, paused: !isRunning))` 或 `CADisplayLink`（支持 120Hz ProMotion）读取实时 `remaining = max(0, phaseEndUptime - systemUptime)`。
  - 展示秒数严格使用 `Int(ceil(remaining))` 格式化为 `String(format: "%02d:%02d", sec / 60, sec % 60)`，配合 `.monospacedDigit()`，**严禁使用 `.contentTransition(.numericText())`（避免数字机械翻滚）**。
  - App 退回后台再切回前台（`scenePhase == .active`）时，直接用 `systemUptime` 校准当前精确阶段与剩余秒数。

### 2.2 一镜到底与底栏「单一快入慢出弹簧」收缩
- `MainStageView` 的根布局为单一 `VStack(spacing: 0)`：
  - `TopBarView`（固定 `44pt`）
  - `HeroTimerCardView`（`.frame(maxHeight: .infinity)`，自动吃满释放出的垂直空间）
  - `BottomDockView`（高度受 `isActive` 驱动：`isActive ? 70 : 132`）
  - 底部额外安全内边距：`.padding(.bottom, isActive ? 14 : 28)`
- 整个状态切换包裹在**唯一一次** `withAnimation(.spring(response: 0.44, dampingFraction: 0.84))` 中：
  - `BottomDockView` 高度与底部 `padding` 同步动画，视觉上形成**单一、流畅、快入慢出的向下收缩弹簧轨迹**，主卡片自然平滑增高 `+76pt`。
  - Active 态左右按钮固定 `.frame(width: 76, height: 40)`，中央 `DualActionPauseButton` 固定 `.frame(maxWidth: .infinity, minHeight: 58, maxHeight: 58)`，绝不缩小。

### 2.3 双功能中央暂停键（`DualActionPauseButton`）
- 使用 `DragGesture(minimumDistance: 0)` 捕获精确按下/抬起时间戳（配合 `TimelineView` 或 `CADisplayLink` 驱动进度 `0 → 1`）：
  - `elapsed < 0.135s` 松手：立即触发暂停/继续（短按死区内不显示充能环和停止方块）。
  - `elapsed >= 0.135s`：平滑切换图标为 Stop 圆角方块，用 `Capsule().trim(from: 0, to: progress)` 绘制外圈描边环 + 内部 `GeometryReader` 左向展开的渐变底色，颜色直接读取当前 `phase.holdRingColor` / `phase.holdWashGradient`（绿/琥珀/蓝/灰）。
  - `elapsed >= 0.800s`：触发 `.medium` 触感 + 结束训练返回 Ready 首页。
  - `0.135s <= elapsed < 0.800s` 松手：以 `.spring(response: 0.26, dampingFraction: 0.72)` 弹性归零，恢复 Pause/Play 图标，**不切换暂停状态**。

### 2.4 无损混音与独立音量（`AudioSessionManager` + `AcousticEngine`）
- 预加载 4 个 `.wav` 文件为 `AVAudioPCMBuffer`，挂在常驻 `AVAudioEngine` + `AVAudioPlayerNode` 上实现 `< 15ms` 零延迟触发；通过 `playerNode.volume = settings.alertVolume` 实现独立音量控制。
- **Smart Ducking 黄金流程**：
  1. 空闲与倒计时中保持：`session.setCategory(category, mode: .default, options: [.mixWithOthers])`（`category = silentBypass ? .playback : .ambient`）。
  2. 触发响铃前（若 `ducking == true`）：切换为 `options: [.mixWithOthers, .duckOthers]` 并 `setActive(true)`，记录 `duckReleaseDeadline = now + clipDuration`。
  3. 到达 `duckReleaseDeadline`（由单调 `Task.sleep` 守护，叠加音效时顺延截止时间）：切回 `options: [.mixWithOthers]` 并调用 `try? session.setActive(false, options: .notifyOthersOnDeactivation)`，确保 Spotify / Apple Music 立即恢复 100% 音量。
- **后台保活声音**：在 `Info.plist` 开启 `UIBackgroundModes: audio`；训练期间若进入后台，可通过静默极低功耗后台调度或本地精准预排程声音确保锁屏准点敲响铜铃。
- **来电中断恢复**：监听 `AVAudioSession.interruptionNotification`，在 `.ended` 时重启 `AVAudioEngine`。

### 2.5 灵动岛与锁屏 Live Activity（`ActivityKit` + `AppIntents`）
- `BoutActivityAttributes.ContentState` 字段：`phase`, `roundIndex`, `totalRounds`, `isInfinite`, `roundTag`, `isPaused`, `phaseEndDate: Date`, `pausedRemainingSeconds: Int`。
- 未暂停时使用系统原生零耗电倒计时组件：`Text(timerInterval: Date()...state.phaseEndDate, countsDown: true)`，即使 App 被系统挂起也能在锁屏/灵动岛毫秒级精准跳秒。
- 展开态与锁屏卡片内置两颗 `AppIntent` 按钮（`PauseResumeBoutIntent` / `SkipPhaseBoutIntent`），点击后通过 App Group 共享状态同步主引擎。

---

## 3. App Store 全球上架前必查清单

- [ ] **Bundle ID & Capabilities**：主 App 与 Widget Extension 配置同一 App Group；开启 `Audio, AirPlay, and Picture in Picture` 后台模式与 `Push Notifications`（非必须，本地 ActivityKit 无需远程推送）。
- [ ] **Privacy Manifest (`PrivacyInfo.xcprivacy`)**：声明 `UserDefaults` API 使用原因（`CA92.1`），App Store Connect 隐私营养标签申报 **Data Not Collected**。
- [ ] **本地化元数据**：至少准备 8 套语言的 App Name、Subtitle、Keywords 与 6.9"/6.5" 商店截图（优先开通海外 174 地区含港澳台；中国大陆区如需上架需另备 ICP 备案）。
- [ ] **真机 120Hz 回归测试**：覆盖 iPhone 15/16 Pro（灵动岛 + ProMotion）、SE 小屏（验证底栏收缩与大字不截断）、物理静音开关测试、Spotify/Apple Music 后台连续 6 回合 Ducking 恢复测试。

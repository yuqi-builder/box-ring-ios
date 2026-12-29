# Box Ring — UE 动效、手势与声学触感规范（Motion, Gestures, Acoustics & Haptics）

> **核心理念**：极简 App 的“降维打击”感，50% 来自视觉克制，**50% 来自物理一致的弹簧曲率、零延迟跟手反馈、以及声音与线性马达的毫秒级咬合**。  
> **实时交互参考**：在本地浏览器直接打开 [design-reference/motion-lab.html](./design-reference/motion-lab.html)，可切换到 **`0.5×` / `0.25×` 慢放模式**逐帧检验全部 7 大动效与三档物理手感。

---

## 1. 弹簧物理预设体系（Spring Physics Spec）

v1.0 默认采用 **`Apple Crisp`** 物理阻尼体系（克制、零多余晃动、干脆利落）；如需调校弹性，可对照以下 3 组基准参数：

| 预设名 | 气质 | iOS SwiftUI 参数 | Android Jetpack Compose 参数 | Web CSS 参考曲线 |
| :--- | :--- | :--- | :--- | :--- |
| **`Apple Crisp`（默认）** | 苹果旗舰级丝滑，快入慢出微过冲 | `.spring(response: 0.44, dampingFraction: 0.84)` | `spring(dampingRatio = 0.84f, stiffness = 360f)` | 底栏：`cubic-bezier(0.16, 1.07, 0.28, 1)` (`480ms`)<br/>通用：`cubic-bezier(0.22, 1.0, 0.36, 1)` (`440ms`) |
| `Damini Bouncy` | 轻快 Q 弹，微过冲明显 | `.spring(response: 0.48, dampingFraction: 0.72)` | `spring(dampingRatio = 0.72f, stiffness = 300f)` | 底栏：`cubic-bezier(0.14, 1.14, 0.28, 1)` (`540ms`) |
| `Swiss Snappy` | 硬件机械瞬态，极致干脆 | `.spring(response: 0.30, dampingFraction: 0.88)` | `spring(dampingRatio = 0.88f, stiffness = 520f)` | 底栏：`cubic-bezier(0.12, 1.05, 0.24, 1)` (`360ms`) |

---

## 2. 七大核心 UE 动效逐项规格（Choreography Breakdown）

### UE #1：一镜到底开练 & 底栏「单一快入慢出弹簧」向下收缩（核心标志动效）
从 `Ready` 切入 `Active`（以及重置返回 `Ready`）必须在同一个共享舞台上完成，**严禁页面路由跳转**：

1. **底栏整体向下收缩（严格单一动画，禁止多段割裂）**：
   - **单一曲线**：所有与底栏下移相关的几何变化必须绑定在同一条**快入慢出弹簧曲线**上：
     - iOS: `.spring(response: 0.44, dampingFraction: 0.84)`
     - Android: `spring(dampingRatio = 0.84f, stiffness = 360f)`
     - 特征：起步迅猛（快入）、带极轻微弹簧过冲缓冲、落位绵长顺滑（慢出）。
   - **同步几何变化**：
     - 底栏容器高度：`132pt → 70pt`
     - 屏幕底部安全留白：`28pt → 14pt`
     - 主计时卡片 `Hero Card`：随底栏下移自然向下伸展 **`+76pt`**
     - 中央倒计时数字：平滑放大 `scale 1.0 → 1.10`
     - Ready 操控区（3 胶囊 + 开始按钮）：同步沿向下方向轻移 `translateY(+18pt)` + `opacity 1 → 0`（前 `200ms` 淡出，绝不与下沉方向反向打架）
     - Active 悬浮操控坞：从上方就绪中心位 `translateY(-28pt)` 单轨滑落至 `translateY(0)` + `opacity 0 → 1`（**不对整个操控坞做额外缩放**，避免中央暂停键产生缩放跳动）
   - **按钮尺寸差异**：
     - 左右按钮（`重来` / `跳过`）以紧凑小胶囊落位：**`76×40pt`**
     - 中央漆黑暂停键保持完整高度与宽度：**`~116×58pt`（不缩小）**
2. **顶栏与卡片内部元素同步 Morph**：
   - Ready 左上预设胶囊 & 右上设置按钮：`opacity 1 → 0` + `translateY(-12pt)`
   - Active 顶栏居中 `● R01 / 06` 胶囊：`translateY(-12pt) → 0` + `opacity 0 → 1`
   - 卡片内 Ready 状态徽章与分段横杠淡出；左上角 `● WORK · WARMUP` 从左侧 `translateX(-12pt)` 滑入；底部进度条从下方 `translateY(+16pt)` 升起。

### UE #2：双功能中央暂停键（短按暂停 / 长按 0.8s 状态色充能结束）
彻底取消底部冗余的文字提示，将全部控制收拢到 `58pt` 漆黑光泽暂停键：

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Depressed: PointerDown (微缩至 0.96, 90ms)
    Depressed --> TogglePause: PointerUp 且耗时 <= 135ms (即时暂停/继续 + Medium Haptic)
    Depressed --> Charging: 持续按住 > 135ms (图标切为 Stop 方块)
    Charging --> Charging: 135ms -> 800ms 线性充能 (描边环 0->100%, 内部渐变 0->100%, 缩放 0.96->0.93, 递密震感滴答)
    Charging --> ElasticCancel: 满格前松手/取消 (260ms 弹性回弹归零, 恢复 Pause/Play 图标, 不切换暂停状态)
    Charging --> EndAndReset: 满 800ms (Medium 重震 + 高音提示 + 结束并返回 Ready 首页)
    TogglePause --> Idle
    ElasticCancel --> Idle
    EndAndReset --> Idle
```

- **核心细节硬要求**：
  1. **135ms 轻点死区（Tap Deadzone）**：`0–135ms` 内只做轻柔按压微缩 `0.96`，**绝不亮起充能环或切 Stop 图标**，确保正常点击暂停/继续零误闪、极致跟手。
  2. **充能配色严格同步当前背景阶段色**：
     - `work`（绿背景）：翡翠绿描边环 `#34D399` + 绿色渐变底
     - `final`（琥珀背景）：琥珀金描边环 `#FBBF24` + 琥珀渐变底
     - `rest`（蓝背景）：冰川蓝描边环 `#60A5FA` + 蓝色渐变底
     - `prep`（灰背景）：冷银灰描边环 `#CBD5E1` + 银灰渐变底
  3. **充能期间渐进节拍**：滴答间隔随进度 `p ∈ [0, 1]` 线性缩短 `intervalMs = 220 - p * 140`（从 `220ms` 加快到 `80ms`），同步触发递增感微震，形成极强心理确认感。
  4. **中途松手零副作用**：只要按住超过 `135ms` 进入充能态，在 `800ms` 前松手仅弹簧回弹归零，**绝不能误触发暂停/继续**。
  5. **拳套大热区协同**：开启 `gloveMode` 时，轻拍主计时卡片空白区也可随时一键暂停/继续。

### UE #3：零抖动纯净秒级倒计时（NO Mechanical Digit Roll）
- **铁律**：**禁止**为倒计时数字添加上下机械翻滚/滑动切换动画。
- 每跨 1 秒，以严格等宽数字（`tabular-nums slashed-zero`）做干脆的瞬时数值更新，视觉稳定度拉满。
- **阶段态微呼吸反馈**：
  - `final`（最后 10 秒，未暂停）：整组数字做克制的 `1Hz` 呼吸微脉动（`scale 1.0 → 1.028 → 1.0`）。
  - `isPaused == true`：数字不透明度做 `1.8s` 轻柔呼吸淡入淡出（`0.42 ↔ 0.62`），清晰传达暂停态而不刺眼。

### UE #4：呼吸氛围光雾 & 动态斜纹进度条
- **光雾层**：4 组背景雾球层之间采用 `560ms ease` 不透明度交叉溶解（Crossfade），顶部与中部两颗雾球以 `7.5s` / `9.0s` 周期做极缓正弦漂移（位移 `±14pt`、缩放 `1.0 → 1.08`），营造“有生命力的光感玻璃”。
- **进度条**：
  - 宽度随单调时钟以 60/120fps 平滑增长（最小保底 `4%` 保持圆头造型）。
  - `work` / `final` 阶段叠加 `-45°` 半透明白色斜纹高光，以 `20pt/s` 匀速向右流动；暂停时立即冻结流动。
  - `rest` 阶段关闭斜纹，呈现纯净柔和的冰川蓝实色。

### UE #5：声学玻璃冲击波 & 卡片微后坐力（Acoustic Shockwave）
每次响起**回合开始铜铃 / 10 秒木棒三连敲 / 回合结束双铃 / 全部完成三铃**时，同步从屏幕中心向外发射一枚与当前阶段同色的玻璃折射光环：
- 起始：`diameter 210pt, scale(0.45), opacity(0.85), strokeWidth 3pt`
- 结束（`720ms`, `cubic-bezier(0.16, 1, 0.3, 1)`）：`scale(1.95), opacity(0), strokeWidth 0.5pt`
- 主计时卡片同步执行一次极克制的弹性后坐力脉冲：`scale 1.0 → 1.018 → 1.0`（`380ms` 弹簧曲线），让“听见铜铃”与“看见屏幕震动”融为一体。

### UE #6：解耦滚轮 & 背景景深虚化（Depth-of-Field Sheet）
- 打开任一独立滚轮 Sheet 时：
  - 底层主舞台在 `360ms` 内同步执行 `scale(0.955)` + `blur(6pt)` + `opacity(0.62)`（锚点 `top center`），产生高级空间层次。
  - 滚轮采用原生惯性吸附（每格 `52pt`），每越过一个刻度立即播放微弱机械棘轮声并触发 `Selection Haptic`，实时刷新底层数值。

### UE #7：单回合编排交错进场（Staggered Cascade）
- 从设置页进入「单回合编排」时，页面向右推入，同时每张回合卡片以 **`45ms` 递增延迟**依次从 `translateY(+22pt) + scale(0.97) + opacity(0)` 弹簧跃入 `identity`。

---

## 3. 专业声学与无损音乐混音规范（Acoustics & Smart Ducking）

### 3.1 音效资产清单（本地无损打包，0 网络依赖）
全部提示音需预加载至内存低延迟播放缓冲（首帧延迟 `< 20ms`）：
1. **经典铜铃（`bell`，默认）**：真实拳台金属铜铃采样（主频 ~`780Hz` + 金属泛音列 + 自然长尾余韵 `~1.4s`）
   - 回合开始：单响（`t = 0s`）
   - 回合结束进休息：双连响（`t = 0s, 0.24s`）
   - 全部回合完成：三连响（`t = 0s, 0.24s, 0.48s`）
2. **电子蜂鸣（`buzzer`）**：清晰穿透型格斗赛场蜂鸣器（适合极嘈杂拳馆）
3. **木棒拍板（`clapper`）**：
   - 作为最后 10 秒 / 30 秒警示默认固定音效：**清脆干木三连敲**（`t = 0s, 0.13s, 0.26s`）
   - 也可在设置中被选为主回合提示音风格
4. **节拍微滴答（`tick`）**：
   - 滚轮拨动、准备期 3-2-1 倒数、长按充能递密节拍使用极短促清脆的高频瞬态音（`~40ms`）

### 3.2 Smart Ducking（智能压低）铁律状态机
**彻底解决竞品最大差评（把 Spotify 暂停或卡死在半音量）**：
1. 常规空闲与倒计时期间：**绝不持有**独占音频焦点或 Ducking 标志（iOS 保持 `.mixWithOthers`；Android 不请求 Focus），背景音乐 100% 原音播放。
2. 提示音即将触发前（或触发瞬间）：
   - 若 `ducking == true`：短暂激活 Ducking（iOS 叠加 `.duckOthers`；Android 请求 `AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK`）。
   - 计算本次音效序列总时长 `clipDurationMs`（单铃 `1200ms` / 双铃 `1450ms` / 三铃 `1700ms` / 木棒三连敲 `700ms`）。
3. 定时器精确在 `clipDurationMs` 结束后（若有新音效叠加则重置截止时间戳防提前释放）：
   - **强制立即释放 Ducking**（iOS 切回仅 `.mixWithOthers` 并调用 `setActive(false, options: .notifyOthersOnDeactivation)` 或恢复无 Duck 会话；Android 调用 `abandonAudioFocusRequest`），保证 Spotify / Apple Music / 播客毫秒级恢复 100% 音量。
4. **独立提示音音量**：应用内滑块（`10% – 100%`，默认 `85%`）直接控制内部音频引擎播放器节点增益（`AVAudioPlayerNode.volume` / `SoundPool.setVolume`），完全独立于系统媒体音乐音量。
5. **静音键穿透（iOS）**：开启时音频类别使用 `.playback`（忽略硬件静音开关）；关闭时改用 `.ambient`（遵循硬件静音开关）。

---

## 4. 双端原生触感映射表（Haptics Choreography）

| 触发事件 | 触感意图 | iOS 原生实现 | Android 原生实现 |
| :--- | :--- | :--- | :--- |
| 滚轮滑动每格 / 开关切换 / 跳过 | 精密棘轮轻点 | `UISelectionFeedbackGenerator().selectionChanged()` | `PRIMITIVE_TICK`（降级 `HapticFeedbackConstants.CLOCK_TICK`） |
| 点击开始 / 短按暂停继续 / 重来 / 满格重置 | 沉稳机械确认 | `UIImpactFeedbackGenerator(style: .medium).impactOccurred()` | `PRIMITIVE_THUD` / `PRIMITIVE_CLICK` |
| 回合开始铜铃 | 金属撞击 + 衰减余震 | `CoreHaptics`（瞬态 `sharpness 0.85, intensity 1.0` + `180ms` 衰减持续波形） | `VibrationEffect.Composition`：`PRIMITIVE_CLICK(1.0)` + `50ms` + `PRIMITIVE_LOW_TICK(0.45)` |
| 最后 10 秒木棒三连敲 | 三连紧迫拍击 | `CoreHaptics` 三连瞬态（`0ms / 130ms / 260ms`, `intensity 0.85`） | 三连 `PRIMITIVE_QUICK_RISE`（间隔 `130ms`） |
| 回合结束进休息 / 全部完成 | 双/三连厚重收尾 | `UINotificationFeedbackGenerator().notificationOccurred(.success)` + 同步双瞬态 | 双连 `PRIMITIVE_THUD`（间隔 `240ms`） |
| 长按暂停键充能过程（`135–800ms`） | 越接近重置越密集的心跳感 | 间隔 `220ms → 80ms` 的递增 `UIImpactFeedbackGenerator(style: .rigid)`（`intensity: 0.35 → 0.95`） | 间隔递减的 `PRIMITIVE_LOW_TICK`（`scale: 0.35f → 0.95f`） |

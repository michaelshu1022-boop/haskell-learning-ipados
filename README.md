# λ Haskell — iPadOS 原生交互式学习专著（V3 λ Atelier）

> **Learn You a Haskell for Great Good!** 出版级中文交互精读专著与纯函数式可视化实验平台 — 专为 **iPadOS 17.7.8+** 与 **Xcode 26.6** 打造的原生 SwiftUI 应用（零外部第三方包依赖，100% 离线编译与运行，ProMotion 120Hz 锁帧渲染）。V3 将专著学习做成可触摸的平板感官工作室。

---

## V3 λ Atelier 架构与核心亮点

V3 在保留全部课程、进度与快捷键的前提下，把界面从静默出版栏升级为 **感官工作室**：
- **流体玻璃导航**：Regular 宽度改为左侧退让的玻璃模式坞；iPadOS 26+ 使用 Liquid Glass，更早系统回退为材质玻璃。
- **昼夜天色画布**：暖纸 / 深墨 / 昼夜三态。昼夜模式按真实时刻插值晨昏、正午与夜空。
- **杂志级阅读开篇**：章节号作为大号衬线水印，正文仍保持约 72ch 行宽。
- **概念卡片感官台**：3D 倾斜翻转、掌握进度环、阻尼滚轮自评（快捷键 1 / 2 / 3 仍可用）。
- **归约阻尼滑轨**：步进可用大颗粒滑块拖动，并保留编号跳步。
- **演算板双手分工**：界面退让，左手径向工具盘负责钢笔 / 橡皮 / 纸纹 / 撤销，右手或 Apple Pencil 负责书写。
- **克制动效与反馈**：弹簧按压、步进触感与轻声系统点击；`减弱动态效果` 时关闭弹性位移。

全部 6 个学习模块仍共用 `EditorialDirectoryLayout` 目录列与专著画布，搭配自研缓存词法高亮（`HaskellSyntaxHighlighter`）与预编译 120fps Lottie V2 引擎。

| 模块 | 内容深度与交互体验 |
| :--- | :--- |
| **14 章精读专著 (`精读`)** | 完整覆盖 LYAH 14 章中文精读，采用 *Warm Paper（暖纸）* 与 *Deep Ink（深墨）* 双主题排版、72ch 黄金阅读行宽、**84/84 全覆盖预期输出**的语法高亮代码板（支持内联切换 `:: 类型签名` 与 `运行输出`）、**核心心智模型卡片 (`mentalModel`)**、**核心定律公式 (`keyLaws`)**、**现代工程映射 (`engineeringBridge`：Swift / Rust / TypeScript 对比)**、GHC 扩展速览、交互随堂测验与 Apple Pencil 演算笔记。 |
| **归约步进实验室 (`归约步进`)** | **12 套**可逐帧推演的 Call-by-Need 惰性求值与 Thunk 共享归约场景（**24 个变体**，含 Writer/Reader/Functor Fusion/Lens 新场景），支持零布局抖动的 120fps 红点（Redex）高亮、触控步进滑块与堆内存注解；配合**数学动效影院**（**8 套预编译 Lottie 交互矢量动效** + **3 部 Manim 高清教学影片**），单件聚焦放映，零后台帧率开销。 |
| **类型类图谱 & Typed Holes (`类型类图谱`)** | 全新重构的宽敞 **`1160 × 680` 代数格图谱**（4 大聚类、**20 个核心类型类节点**含 `Comonad` / `MonadReader` / `MonadState`、21 条无遮挡贝塞尔血缘边），纯 GPU 缩放平移 + 智能血缘聚焦与下方全宽专著检视器；内置 **15 道交互式 Typed Holes (`_`) 约束统一推导挑战**。 |
| **实战模式 (`实战模式`)** | **12 篇**生产级纯函数式架构模式专著（涵盖 Newtype 零成本抽象、Smart Constructor、代数状态机、Recursion Schemes `cata`/`ana`、STM 并发与 QuickCheck 属性测试），提供**反模式 vs. 地道 Haskell** 语法高亮双栏对比、演练示例与预期求值输出，并支持「已掌握」进度追踪。 |
| **概念卡片 (`概念卡片`)** | **56 张**间隔复习与核心类型签名 3D 翻转记忆卡（支持 `减弱动态效果` 自动平滑淡入淡出），统一左侧卡组目录支持按「全部 / 待复习 / 已掌握」与 4 大阶段分组筛选及单卡快跳，完整保留 `Space` / `1` / `2` / `3` / `←` / `→` 外接键盘快捷键与通关印章庆贺动效。 |
| **Hackage 速查 (`Hackage 速查`)** | **45 条**精选 GHC 9.x `base` 核心签名（每条均附**实用示例、预期输出与必须满足的代数定律**）+ 后台异步懒加载的离线 **Hackage 全量索引（13,266 条签名 · 1,500 个热门包）**，采用统一的 `EditorialDirectoryLayout` 与 120fps 有界虚拟列表渲染。 |
| **Apple Pencil 推导演算板 (`PencilKit`)** | 按章节持久化的原生 `PKCanvasView` 手写草稿板，配合纸纹/深墨网格底纹，随时在旁手写 λ-演算、类型推导树与函子交换图。 |
| **预编译 120fps Lottie V2 引擎 (`LottieEngine`)** | 自研零依赖 Bodymovin v5.7.4 渲染引擎：`LottieCache` 一次性预编译图层父链、静态 `Path` 与 Paper/Ink 双主题色板，零每帧堆分配；`LottiePlayerView` 通过隔离的 `TimelineView` + 异步 `Canvas` 消除父视图与 `ScrollView` 无效化，离屏自动暂停（0% 后台 CPU/GPU）；亦预留 `#if canImport(Lottie)` 条件编译接口。 |

---

## 目录结构 / Project Layout

```text
HaskellLearning/
├── App/
│   ├── HaskellLearningApp.swift      # @main 主窗口 + 多窗口章节精读场景与快捷键命令
│   └── RootShellView.swift           # 恒定 6 模式 NavigationSplitView / Compact TabView 主壳
├── Theme/
│   ├── EditorialTheme.swift          # Warm Paper / Deep Ink / Circadian 调色板、语法高亮与 Dynamic Type
│   ├── EditorialComponents.swift     # EditorialDirectoryLayout、HaskellSyntaxHighlighter、CodePlateView、EditorialLambdaMonogram
│   ├── AtelierMotion.swift           # 弹簧动效、触感与轻声反馈
│   ├── AtelierGlass.swift            # Liquid Glass / 材质回退与昼夜画布
│   └── AtelierControls.swift         # 阻尼滚轮、步进滑轨、径向工具盘与模式坞
├── Models/
│   ├── CurriculumModels.swift        # 全部 9 份离线课程与索引 JSON 的 Codable 模型
│   └── AppStateStore.swift           # @Observable 全局状态与 UserDefaults 持久化
├── Services/
│   └── CurriculumRepository.swift    # 异步课程加载、O(1) 字典索引与 Hackage 全量索引懒加载
├── LottieEngine/
│   ├── LottieModel.swift             # Bodymovin v5 弹性 Codable 模型
│   ├── LottieEvaluator.swift         # 预编译零分配关键帧插值、CoreGraphics 路径与双主题色彩映射
│   └── LottiePlayerView.swift        # 零无效化 ProMotion LottieAnimationView & 交互动效图板
├── Features/                         # 6 大统一目录模块与 PencilKit 演算板（Reader, Reduction, Typeclass, Mastery, Hackage）
├── Resources/
│   ├── Data/                         # 9 份离线课程、图谱、实战模式、卡片与 Hackage 全量索引 JSON
│   ├── Lottie/                       # 8 套预编译教学 Bodymovin JSON 动效
│   └── Media/                        # 3 部 Manim 高清教学动画 MP4
├── Assets.xcassets/                  # 1024×1024 AppIcon 与 AccentColor
└── Info.plist                        # 多任务 Split View、Stage Manager 多窗口、全方向与指针支持
```

---

## 使用 Xcode 26.6 编译并部署到 iPad（iPadOS 17.7.8）

本工程**零外部 Swift Package Manager 依赖**，可直接在离线 macOS 环境下通过 **Xcode 26.6** 编译并安装至实体 iPad（支持 iPadOS 17.0 ~ 17.7.8 及更高版本）。

### 1. 打开工程
```bash
open HaskellLearning.xcodeproj
```
> 若你新增或移动了 `.swift` 文件，可运行 `python3 scripts/generate_xcodeproj.py` 自动重新同步 `HaskellLearning.xcodeproj`，随后运行 `python3 scripts/verify_swift_project.py` 执行全量语法、iPadOS 17 API、V2 资源与工程完整性审计。

### 2. 配置签名（Signing & Capabilities）
1. 在左侧项目导航器中选中根节点 **`HaskellLearning`** → 选择 Target **`HaskellLearning`** → 切换到 **Signing & Capabilities** 标签页。
2. 勾选 **Automatically manage signing**。
3. 在 **Team** 下拉菜单中选择你的个人 Apple ID（免费个人开发者账号即可部署至自己的 iPad）或付费 Apple Developer Team。
4. 若提示 Bundle Identifier 冲突，将 `com.michaelshu.haskelllearning.ipad` 修改为你专属的反向域名（例如 `com.yourname.haskelllearning.ipad`）。

### 3. 开启 iPad 开发者模式并连接真机
1. 使用 USB-C / Lightning 数据线将 iPad（iPadOS 17.7.8）连接至 Mac，并在 iPad 弹窗中轻点 **「信任此电脑」**。
2. 在 iPad 上打开 **设置 → 隐私与安全性 → 开发者模式**，开启后按提示重启设备。
3. 在 Xcode 顶部工具栏的设备选择器中选中你的 iPad（支持 USB 或同一局域网下的 Wi-Fi 无线调试）。
4. 按下 **`Cmd + R`** 编译并运行！首次安装后如系统提示「不受信任的开发者」，前往 iPad **设置 → 通用 → VPN 与设备管理** 信任对应开发者证书即可打开。

### 4. 构建配置说明
- **Xcode 版本**: 26.6（`LastUpgradeCheck = 2660`）
- **最低系统版本**: `IPHONEOS_DEPLOYMENT_TARGET = 17.0`（完美兼容 iPadOS 17.7.8）
- **设备形态**: `TARGETED_DEVICE_FAMILY = "2"`（纯正 iPad 原生体验）
- **Swift 语言模式**: `SWIFT_VERSION = 5.0`（兼容 Xcode 26，同时完整启用 `@Observable` 与 Swift Concurrency）
- **可选 `lottie-ios` SPM 说明**: 默认使用内置零依赖预编译 `LottieEngine` 渲染全部 8 套动效，无需联网下载任何依赖。如希望切换至 Airbnb 官方 `lottie-ios` 包，可直接在 Xcode 通过 *Package Dependencies* 添加 `https://github.com/airbnb/lottie-ios.git`，代码中的 `#if canImport(Lottie)` 钩子会自动识别。

---

## iPadOS HIG 适配与硬件键盘快捷键

本应用严格遵循 Apple iPadOS Human Interface Guidelines：
- **自适应多任务**：Regular 宽度（全屏、2/3 & 1/2 Split View、Stage Manager）使用左侧玻璃模式坞 + 统一 `EditorialDirectoryLayout` 目录列；Compact 宽度（Slide Over & 1/3 Split View）无缝切换为底部 `TabView`（精读 / 归约 / 图谱 / 更多）与统一目录浮层，全部 6 大模块 100% 可达。
- **多窗口与外接显示器**：支持 Stage Manager 自由缩放与独立「章节精读窗口」（`chapter-window`），便于并排对照不同章节与类型类图谱。
- **指针与触控板**：所有按钮、目录行与代码板均配备 `.hoverEffect(.highlight)`、右键 `.contextMenu` 与跨应用 `.draggable` 代码拖放。
- **辅助功能**：完整支持 Dynamic Type 动态字体、VoiceOver 标签、Increase Contrast（高对比度实时重算调色板与语法高亮色阶）、Bold Text 以及 Reduce Motion（减弱动态效果）。

长按外接键盘 **`Cmd (⌘)`** 键即可随时呼出 iPadOS 原生快捷键提示浮层（不占用任何系统保留快捷键如 `Cmd+H` / `Cmd+Tab` / `Cmd+Space` / `Cmd+W`）：

| 快捷键 | 功能说明 |
| :--- | :--- |
| `⌘ + 1` ~ `⌘ + 6` | 在 6 个学习模式间快速切换（精读 / 归约步进 / 类型类图谱 / 实战模式 / 概念卡片 / Hackage 速查） |
| `⌘ + [` / `⌘ + ]` | 切换至上一章 / 下一章精读 |
| `⌘ + T` | 在 **暖纸 Paper**、**深墨 Ink** 与 **昼夜 Circadian** 氛围间循环切换 |
| `⌘ + ⇧ + P` | 打开 / 关闭当前章节的 Apple Pencil 推导演算板 |
| `⌘ + ⇧ + O` | 在独立窗口中并排打开当前精读章节 |
| `Space` / `1` `2` `3` / `←` `→` | 在「概念卡片」模式下翻转卡片、自评掌握程度与切换上一张 / 下一张 |

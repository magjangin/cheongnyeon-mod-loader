[한국어](README.md) · [English](README.en.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md)

> 本文是韩文 README 的翻译。（`AGENTS.md` 为韩文。）

# 청년이여 그곳을 나와라 — RGSS2 ModLoader v2.1 (MelonLoader Style + Native SEH Core) & REA Analysis

这是面向基于 RPG Maker VX（`RGSS202E.dll`，x86）的独立游戏 **《청년이여 그곳을 나와라》（直译：年轻人，离开那里）（v2.0.2）** 的模组加载器（MelonLoader 风格控制台 + 原生 x86 DLL 加载器 + Ruby 模组加载器）、跳过剧情、`hwa key` 配置加载器、墙壁陷阱无效化模组以及 REA 静态分析归档。

## 主要功能
- **MelonLoader 风格彩色控制台（`ModLoader::Console`）：**
  - 游戏启动时会同时打开一个专用控制台窗口（`AllocConsole` + `WriteConsoleW`，以 UTF-16LE 支持韩文），显示带时间戳、按标签着色的日志，并同时写入游戏根目录的 `log\latest.log`（之前运行的日志会自动保存在 `log\log-hwa\` 中，最多 10 个）。
- **原生 x86 DLL 核心与加载器（`CheongnyeonCore.dll` + `ModLoader.load_dlls`）：**
  - 自动扫描 `Mods\*.dll` 和 `Mods\*\*.dll`，预先校验 PE 架构（x86/x64/.NET），然后通过 `LoadLibraryExW(LOAD_WITH_ALTERED_SEARCH_PATH)` 安全加载，连子文件夹中的依赖 DLL 也一并加载。
  - **SEH 崩溃隔离（`__try / __except`）：** 即使用户 DLL 内部发生 `0xC0000005` 等原生异常，游戏也不会退出，而是把异常代码记录到日志中，并只自动禁用该 DLL（`[FAULTED/DISABLED]`）。
  - **`CheongnyeonHostAPI`（`Mod_Init(const CheongnyeonHostAPI* host)`）：** 默认提供 `hGameExe`、`hRgssDll`、`get_game_hwnd`、线程安全的 `log_info/warn/error`、`eval_ruby`（`RGSSEval`）、`get_rgss_export`、`patch_memory`（`VirtualProtect` + `FlushInstructionCache`）、`hook_iat`（PE IAT Hook）、`find_pattern`（AoB 扫描器）。
  - 可选的生命周期回调（`Mod_GetInfo`、`Mod_Init`、`Mod_OnLoad`、`Mod_OnUpdate`、`Mod_OnMapLoad`、`Mod_OnUnload`）通过单一的原生分派（`Core_Dispatch*`）高速调用。
  - [`native_sdk/`](native_sdk/) 中提供核心源码（`cheongnyeon_core.c`）、SDK 头文件（`cheongnyeon_mod_sdk.h`）、示例 DLL（`sample_mod.c`）和 x86 构建脚本（`build_sample.bat`）。
- **Hook 参考资料自动转储器（`Mods/05_hook_dumper.rb` — 相当于 Unity 的 `Assembly-CSharp` / `dump.cs`）：**
  - 在 `hwa key\config.txt` 中设置 `dump_hooks = true` 并保存后，约 0.2 秒内就会在游戏文件夹内的 `HookDump\`（`Mods\` 旁边）自动生成以下参考资料（为保护原始游戏数据，已通过 `.gitignore` 排除在 Git 跟踪之外）。
    - `RGSS_Reference.rb`：运行时全部类·模块（232 个）及其单例/实例方法·参数个数的转储
    - `Scripts_Source/` + `Scripts_Index.txt`：提取游戏内置 `scripts.rvdata` 全部 109 个段的源码
    - `Maps_And_CommonEvents.txt`：全部地图（73 个）·公共事件（8 个）·`$game_switches`/`$game_variables` 的 ID-名称对照表
    - `Audio_And_BGM.txt`：`Audio/BGM·BGS·ME·SE` 的完整文件列表，以及各地图·事件所播放 BGM 的对照表
    - `Hookable_Summary.md`：主要 Hook 点及 Ruby/DLL 回调速查表
- **窗口大小实时调整（`Mods/04_window_resize.rb`）：**
  - 解除默认 544×416 固定窗口的限制，启用鼠标拖动调整大小和最大化按钮。
  - 无需快捷键，只要修改并保存 `hwa key\config.txt` 中的 `window_width`、`window_height`、`window_resizable`、`window_borderless`，即使在游戏运行中分辨率也会立即改变（例如 `1280×720`、`1280×729`、`1920×1080` 等，可自由输入）。
- **跳过剧情（`Mods/03_story_skip.rb`）：**
  - 修改并保存 `hwa key\config.txt` 中的 `story_skip = true / false` 后，即使在游戏中也会实时立即跳过对话框以及过场的等待/淡入淡出/色调/闪烁/震动。
  - 不会触碰选项（`102`）、数值输入（`103`）、标题地图（`Map001`）以及并行处理的计时器事件，因此不会打乱游戏进程；被跳过的台词会以 `[SKIP]` 日志留在控制台中。
- **`hwa key` 实时文本设置（`hwa key\config.txt` — 保存时自动热重载）：**
  - `console = true`：是否显示 MelonLoader 风格的控制台窗口（实时显示/隐藏）
  - `window_width = 1280` / `window_height = 720` / `window_resizable = true` / `window_borderless = false`：窗口分辨率·调整大小·无边框全屏（为 `0` 时使用默认的 544×416）
  - `story_skip = false`：自动跳过剧情/对话/过场
  - `wall_trap_off = true`：使与墙壁相关的陷阱无效（`Map002`、`Map006`、`Map059` 等 31 个事件）
  - `all_trap_god = false`：对所有陷阱无敌（阻止所有 `gameover*` 图片及返回标题）
  - `speed_boost = false`：移动速度 2 倍
  - `warp_map_id = 0`：开始新游戏时传送到指定楼层（`0`=默认，`2`=7 层，`14`=6 层，`19`=5 层，`27`=4 层，`34`=3 层，`45`=2 层，`56`=1 层）
  - `dump_hooks = false`：保存为 `true` 时，立即在游戏文件夹内的 `HookDump\` 中生成 Hook 参考资料（`RGSS_Reference.rb`、`Scripts_Source/`、开关/变量表）
- **原作 Bug 修复（`Mods/01_title_visibility_fix.rb`）：**
  - 防止在 `Section097 (OW_MAP_TITLE)` 中没有存档文件（`Save1.rvdata`）时选择 `이어하기`（继续游戏）所引发的 `ENOENT` 崩溃
  - 在标题地图（`Map001`）顶部显示 HUD，内容包括 `hwa key` 状态·跳过剧情快捷键·已加载 DLL 数量

## 构建与部署
```bat
REM 1) （可选）构建示例原生 x86 DLL（需要 Visual Studio C++ x86 工具）
native_sdk\build_sample.bat

REM 2) 将 Mods\*.rb 和 Mods\*.dll 部署到游戏文件夹
deploy.bat
```

## 文档
- [AGENTS.md](AGENTS.md) — 项目交接·架构·失败记录
- [docs-zh-CN/REA_ANALYSIS.md](docs-zh-CN/REA_ANALYSIS.md) — 使用 `rea-hwa` + Ghidra 12.2 进行静态分析的结果
- [docs-zh-CN/TRAPS_ANALYSIS.md](docs-zh-CN/TRAPS_ANALYSIS.md) — 所有楼层（7 层～1 层）的陷阱·公共事件分析

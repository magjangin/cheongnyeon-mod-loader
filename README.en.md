[한국어](README.md) · [English](README.en.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md)

> This is a translation of the Korean README. (`AGENTS.md` is written in Korean.)

# 청년이여 그곳을 나와라 — RGSS2 ModLoader v2.1 (MelonLoader Style + Native SEH Core) & REA Analysis

A mod loader (MelonLoader-style console + native x86 DLL loader + Ruby mod loader), story skip, `hwa key` config loader, wall trap removal mod and REA static analysis archive for the RPG Maker VX (`RGSS202E.dll`, x86) indie game **《청년이여 그곳을 나와라》 (lit. "Young Man, Get Out of There"; v2.0.2)**.

## Key features
- **MelonLoader-style color console (`ModLoader::Console`):**
  - A dedicated console window (`AllocConsole` + `WriteConsoleW`, with UTF-16LE Korean support) opens together with the game, showing logs with timestamps and per-tag colors while also writing them to `log\latest.log` in the game root (logs from previous runs are automatically kept in `log\log-hwa\`, up to 10).
- **Native x86 DLL core & loader (`CheongnyeonCore.dll` + `ModLoader.load_dlls`):**
  - Automatically scans `Mods\*.dll` and `Mods\*\*.dll`, verifies the PE architecture (x86/x64/.NET) in advance, and then safely loads them, including dependent DLLs in subfolders, with `LoadLibraryExW(LOAD_WITH_ALTERED_SEARCH_PATH)`.
  - **SEH crash isolation (`__try / __except`):** Even if a native exception such as `0xC0000005` occurs inside a user DLL, the game does not exit; the exception code is written to the log and only that DLL is automatically disabled (`[FAULTED/DISABLED]`).
  - **`CheongnyeonHostAPI` (`Mod_Init(const CheongnyeonHostAPI* host)`):** Provides `hGameExe`, `hRgssDll`, `get_game_hwnd`, thread-safe `log_info/warn/error`, `eval_ruby` (`RGSSEval`), `get_rgss_export`, `patch_memory` (`VirtualProtect` + `FlushInstructionCache`), `hook_iat` (PE IAT hooking) and `find_pattern` (AoB scanner) out of the box.
  - Optional lifecycle callbacks (`Mod_GetInfo`, `Mod_Init`, `Mod_OnLoad`, `Mod_OnUpdate`, `Mod_OnMapLoad`, `Mod_OnUnload`) are called quickly through a single native dispatch (`Core_Dispatch*`).
  - [`native_sdk/`](native_sdk/) provides the core source (`cheongnyeon_core.c`), the SDK header (`cheongnyeon_mod_sdk.h`), a sample DLL (`sample_mod.c`) and an x86 build script (`build_sample.bat`).
- **Automatic hooking reference dumper (`Mods/05_hook_dumper.rb` — the counterpart of Unity's `Assembly-CSharp` / `dump.cs`):**
  - When you save `dump_hooks = true` in `hwa key\config.txt`, the references below are generated automatically in about 0.2 seconds in `HookDump\` inside the game folder (next to `Mods\`) (excluded from Git tracking via `.gitignore` to protect the original game data).
    - `RGSS_Reference.rb` : a dump of every runtime class and module (232) with their singleton/instance methods and parameter counts
    - `Scripts_Source/` + `Scripts_Index.txt` : the full source of all 109 sections of the game's built-in `scripts.rvdata`, extracted
    - `Maps_And_CommonEvents.txt` : an ID-to-name table of all maps (73), common events (8) and `$game_switches`/`$game_variables`
    - `Audio_And_BGM.txt` : the full file list of `Audio/BGM·BGS·ME·SE` and a table mapping the BGM played per map and event
    - `Hookable_Summary.md` : a cheat sheet of the main hooking points and Ruby/DLL callbacks
- **Real-time window resizing (`Mods/04_window_resize.rb`):**
  - Lifts the default fixed 544×416 window restriction, enabling mouse-drag resizing and the maximize button.
  - Without any shortcut key, editing and saving `window_width`, `window_height`, `window_resizable` and `window_borderless` in `hwa key\config.txt` changes the resolution immediately, even while the game is running (any value can be entered, e.g. `1280×720`, `1280×729`, `1920×1080`).
- **Story skip (`Mods/03_story_skip.rb`):**
  - Editing and saving `story_skip = true / false` in `hwa key\config.txt` immediately skips dialogue windows and cutscene waits/fades/tone changes/flashes/shakes in real time, even during the game.
  - Choices (`102`), number input (`103`), the title map (`Map001`) and parallel-process timer events are left untouched so progression does not get tangled, and skipped lines are left in the console as `[SKIP]` logs.
- **`hwa key` real-time text settings (`hwa key\config.txt` — automatic hot reload on save):**
  - `console = true` : whether to show the MelonLoader-style console window (show/hide in real time)
  - `window_width = 1280` / `window_height = 720` / `window_resizable = true` / `window_borderless = false` : window resolution, resizing, borderless full screen (`0` means the default 544×416)
  - `story_skip = false` : automatically skip story/dialogue/cutscenes
  - `wall_trap_off = true` : disable wall-related traps (31 events in `Map002`, `Map006`, `Map059`, etc.)
  - `all_trap_god = false` : invincibility against all traps (blocks every `gameover*` picture and the return to the title)
  - `speed_boost = false` : 2x movement speed
  - `warp_map_id = 0` : warp to a specific floor when starting a new game (`0`=default, `2`=7th floor, `14`=6th floor, `19`=5th floor, `27`=4th floor, `34`=3rd floor, `45`=2nd floor, `56`=1st floor)
  - `dump_hooks = false` : when saved as `true`, immediately generates the hooking references (`RGSS_Reference.rb`, `Scripts_Source/`, switch/variable tables) in `HookDump\` inside the game folder
- **Fixes for bugs in the original game (`Mods/01_title_visibility_fix.rb`):**
  - Prevents the `ENOENT` crash that occurred in `Section097 (OW_MAP_TITLE)` when choosing `이어하기` (Continue) while there is no save file (`Save1.rvdata`)
  - Shows a HUD at the top of the title map (`Map001`) with the `hwa key` status, the story skip shortcut key and the number of loaded DLLs

## Build and deployment
```bat
REM 1) (Optional) Build the sample native x86 DLL (requires the Visual Studio C++ x86 tools)
native_sdk\build_sample.bat

REM 2) Deploy Mods\*.rb and Mods\*.dll to the game folder
deploy.bat
```

## Documentation
- [AGENTS.md](AGENTS.md) — project handover, architecture, failure history
- [docs-en/REA_ANALYSIS.md](docs-en/REA_ANALYSIS.md) — results of static analysis with `rea-hwa` + Ghidra 12.2
- [docs-en/TRAPS_ANALYSIS.md](docs-en/TRAPS_ANALYSIS.md) — analysis of traps and common events on every floor (7th to 1st floor)

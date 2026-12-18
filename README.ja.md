[한국어](README.md) · [English](README.en.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md)

> この文書は韓国語 README の翻訳です。（`AGENTS.md` は韓国語で書かれています。）

# 청년이여 그곳을 나와라 — RGSS2 ModLoader v2.1 (MelonLoader Style + Native SEH Core) & REA Analysis

RPG Maker VX（`RGSS202E.dll`、x86）ベースのインディーゲーム **『청년이여 그곳을 나와라』（直訳: 若者よ、そこから出ろ）（v2.0.2）** 向けの MOD ローダー（MelonLoader スタイルのコンソール + ネイティブ x86 DLL ローダー + Ruby MOD ローダー）、ストーリースキップ、`hwa key` 設定ローダー、壁トラップ無効化 MOD、および REA 静的解析アーカイブです。

## 主な機能
- **MelonLoader スタイルのカラーコンソール（`ModLoader::Console`）：**
  - ゲームの起動と同時に専用のコンソールウィンドウ（`AllocConsole` + `WriteConsoleW`、UTF-16LE でハングルに対応）が一緒に起動し、タイムスタンプ付き・タグごとに色分けされたログを表示しながら、ゲームルートの `log\latest.log` への同時記録も行います（以前の実行ログは `log\log-hwa\` に最大 10 個まで自動保管）。
- **ネイティブ x86 DLL コアとローダー（`CheongnyeonCore.dll` + `ModLoader.load_dlls`）：**
  - `Mods\*.dll` と `Mods\*\*.dll` を自動スキャンして PE アーキテクチャ（x86/x64/.NET）を事前に検証したうえで、`LoadLibraryExW(LOAD_WITH_ALTERED_SEARCH_PATH)` でサブフォルダの依存 DLL まで安全に読み込みます。
  - **SEH によるクラッシュ隔離（`__try / __except`）：** ユーザー DLL の内部で `0xC0000005` などのネイティブ例外が発生してもゲームは終了せず、例外コードをログに記録したうえで、その DLL だけを自動的に無効化（`[FAULTED/DISABLED]`）します。
  - **`CheongnyeonHostAPI`（`Mod_Init(const CheongnyeonHostAPI* host)`）：** `hGameExe`、`hRgssDll`、`get_game_hwnd`、スレッドセーフな `log_info/warn/error`、`eval_ruby`（`RGSSEval`）、`get_rgss_export`、`patch_memory`（`VirtualProtect` + `FlushInstructionCache`）、`hook_iat`（PE IAT フック）、`find_pattern`（AoB スキャナー）を標準で提供します。
  - 任意のライフサイクルコールバック（`Mod_GetInfo`、`Mod_Init`、`Mod_OnLoad`、`Mod_OnUpdate`、`Mod_OnMapLoad`、`Mod_OnUnload`）を、単一のネイティブディスパッチ（`Core_Dispatch*`）で高速に呼び出します。
  - [`native_sdk/`](native_sdk/) に、コアのソース（`cheongnyeon_core.c`）、SDK ヘッダー（`cheongnyeon_mod_sdk.h`）、サンプル DLL（`sample_mod.c`）、x86 ビルドスクリプト（`build_sample.bat`）を用意しています。
- **フック用リファレンスの自動ダンパー（`Mods/05_hook_dumper.rb` — Unity の `Assembly-CSharp` / `dump.cs` に相当）：**
  - `hwa key\config.txt` で `dump_hooks = true` にして保存すると、約 0.2 秒でゲームフォルダ内の `HookDump\`（`Mods\` の隣）に以下のリファレンスを自動生成します（オリジナルのゲームデータを保護するため、`.gitignore` で Git の追跡対象から除外）。
    - `RGSS_Reference.rb`：ランタイムの全クラス・モジュール（232 個）と、シングルトン/インスタンスメソッド・パラメーター数のダンプ
    - `Scripts_Source/` + `Scripts_Index.txt`：ゲームに内蔵された `scripts.rvdata` の 109 セクションすべてのソースを抽出
    - `Maps_And_CommonEvents.txt`：全マップ（73 個）・コモンイベント（8 個）・`$game_switches`/`$game_variables` の ID と名前の対応表
    - `Audio_And_BGM.txt`：`Audio/BGM·BGS·ME·SE` の全ファイル一覧と、マップ・イベントごとに再生される BGM の対応表
    - `Hookable_Summary.md`：主なフックポイントと Ruby/DLL コールバックのチートシート
- **ウィンドウサイズのリアルタイム調整（`Mods/04_window_resize.rb`）：**
  - デフォルトの 544×416 固定ウィンドウの制限を解除し、マウスドラッグによるリサイズと最大化ボタンを有効にします。
  - ショートカットキーを使わなくても、`hwa key\config.txt` の `window_width`、`window_height`、`window_resizable`、`window_borderless` を編集・保存すれば、ゲームの実行中でもすぐに解像度が変わります（例：`1280×720`、`1280×729`、`1920×1080` など自由に入力可能）。
- **ストーリースキップ（`Mods/03_story_skip.rb`）：**
  - `hwa key\config.txt` の `story_skip = true / false` を編集・保存すると、ゲーム中でもリアルタイムで、会話ウィンドウとカットシーンのウェイト/フェード/色調/フラッシュ/シェイクを即座にスキップします。
  - 選択肢（`102`）、数値入力（`103`）、タイトルマップ（`Map001`）、並列処理のタイマーイベントには手を加えないため進行がおかしくならず、スキップされたセリフはコンソールに `[SKIP]` ログとして残ります。
- **`hwa key` のリアルタイムテキスト設定（`hwa key\config.txt` — 保存時に自動ホットリロード）：**
  - `console = true`：MelonLoader スタイルのコンソールウィンドウを表示するかどうか（リアルタイムで表示/非表示）
  - `window_width = 1280` / `window_height = 720` / `window_resizable = true` / `window_borderless = false`：ウィンドウの解像度・リサイズ・ボーダーレスフルスクリーン（`0` ならデフォルトの 544×416）
  - `story_skip = false`：ストーリー/会話/カットシーンの自動スキップ
  - `wall_trap_off = true`：壁関連のトラップを無効化（`Map002`、`Map006`、`Map059` など 31 個のイベント）
  - `all_trap_god = false`：全トラップに対する無敵（すべての `gameover*` ピクチャとタイトルへの復帰をブロック）
  - `speed_boost = false`：移動速度 2 倍
  - `warp_map_id = 0`：ニューゲーム開始時に特定の階へワープ（`0`=デフォルト、`2`=7 階、`14`=6 階、`19`=5 階、`27`=4 階、`34`=3 階、`45`=2 階、`56`=1 階）
  - `dump_hooks = false`：`true` で保存すると、ゲームフォルダ内の `HookDump\` にフック用リファレンス（`RGSS_Reference.rb`、`Scripts_Source/`、スイッチ/変数表）を即座に生成
- **原作のバグ修正（`Mods/01_title_visibility_fix.rb`）：**
  - `Section097 (OW_MAP_TITLE)` で、セーブファイル（`Save1.rvdata`）がないときに `이어하기`（つづきから）を選ぶと発生していた `ENOENT` クラッシュを防止
  - タイトルマップ（`Map001`）の上部に、`hwa key` の状態・ストーリースキップのショートカットキー・DLL の読み込み数を示す HUD を表示

## ビルドと配布
```bat
REM 1) （任意）サンプルのネイティブ x86 DLL をビルド（Visual Studio の C++ x86 ツールが必要）
native_sdk\build_sample.bat

REM 2) Mods\*.rb と Mods\*.dll をゲームフォルダへ配布
deploy.bat
```

## ドキュメント
- [AGENTS.md](AGENTS.md) — プロジェクトの引き継ぎ・アーキテクチャ・失敗履歴
- [docs-ja/REA_ANALYSIS.md](docs-ja/REA_ANALYSIS.md) — `rea-hwa` + Ghidra 12.2 による静的解析の結果
- [docs-ja/TRAPS_ANALYSIS.md](docs-ja/TRAPS_ANALYSIS.md) — 全階（7 階～1 階）のトラップ・コモンイベントの分析

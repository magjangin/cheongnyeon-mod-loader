[한국어](../docs/REA_ANALYSIS.md) · [English](../docs-en/REA_ANALYSIS.md) · [日本語](REA_ANALYSIS.md) · [简体中文](../docs-zh-CN/REA_ANALYSIS.md)

> このドキュメントは韓国語版の翻訳です。

# REA (`rea-hwa`) 静的解析レポート

- **解析対象:** `H:\청년이여 그곳을 나와라`（SHA-256 ディレクトリツリー: `587640cea00a2f690a6c97005e60154d66f852ddad4bac947ec3c07fdd3d2e75`）
- **使用プロバイダ:** `rea-hwa` MCP（`REA 7.0.0`、Ghidra `12.2`、JDK `25.0.5`）

## 1. `Game.exe` (PE32 / x86)
- **SHA-256:** `771017ca0f9d18978a906d00cd4236c8e9f974f3c7388173492ed8f92901a7e8`
- **サイズ / ImageBase:** `135,168 bytes` / `0x400000`
- **セグメント（6 個）:** `Headers`、`.text`（`28,672B`）、`.rdata`（`12,288B`）、`.data`（`8,192B`）、`.rsrc`（`86,016B`）、`tdb`（`4,096B`）
- **Ghidra 12.2 インベントリ:** 識別関数 **275 個**、定義文字列 **200 個**
- **PE インポート (`inspect_pe_imports`):** 4 つの DLL（`KERNEL32.dll`、`USER32.dll`、`GDI32.dll`、`ADVAPI32.dll`）、計 93 API（`imphash`: `34672f4408b7cd5c5f10d52dae16eaac`）
- **主な RGSS シンボル文字列 (`search_strings`):**
  - `0x4081bc`: `Software\Enterbrain\RGSS2\RTP`
  - `0x408200`: `RGSSSetupFonts`, `RGSSSetupRTP`, `RGSSEval`, `RGSSGameMain`, `RGSSFinalize`, `RGSSInitialize2`
  - `0x408300`: `RGSS Player` / `0x420dc0`: `RGSS2 Player`
- **エントリー (`entry` @ `0x402004`):** `___tmainCRTStartup`（`0x401e24`）を呼び出した後、`Game.ini` を読み込んで `RGSS202E.dll` を動的ロード（`LoadLibraryW`/`GetProcAddress`）する標準的な RPG Maker VX ランチャー。

## 2. `RGSS202E.dll` (PE32 / x86)
- **SHA-256:** `3f8ec6209a117ad6ec24eb748b20631b1b09ee65566e2b98fbe5a7021967e40a`
- **サイズ / ImageBase:** `852,480 bytes` / `0x10000000`
- **エクスポート (`inspect_native_exports`):** 計 **69 個**（`RGSSInitialize2`、`RGSSGameMain`、`RGSSEval`、`RGSSAudioInitialize`、`RGSSGetStringUTF8`/`ACP`/`UTF16`、Ruby 正規表現／エンコーディング関数など）
- **パッキング状態:** `kernel32.dll` インポートが `GetProcAddress`、`GetModuleHandleA`、`LoadLibraryA` スタブに縮小されており、リソース範囲（`RVA 0x1c0368`）がファイルバックされていない実行圧縮（パック済み）バイナリ。

## 3. `Game.rgss2a` (`RGSSAD\x00\x01`)
- **サイズ:** `49,416,885 bytes`（オリジナル）
- **暗号化方式:** 標準 `RGSSAD\x00\x01`（初期キー `0xDEADCAFE`、LCG `key = key * 7 + 3`）
- **収録リソース:** 計 **358 個**（`Data\*.rvdata` 85 個、`Graphics\*`、`Audio\*`）

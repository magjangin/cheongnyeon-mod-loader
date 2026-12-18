[한국어](../docs/REA_ANALYSIS.md) · [English](../docs-en/REA_ANALYSIS.md) · [日本語](../docs-ja/REA_ANALYSIS.md) · [简体中文](REA_ANALYSIS.md)

> 本文档为韩语原版的翻译。

# REA (`rea-hwa`) 静态分析报告

- **分析对象:** `H:\청년이여 그곳을 나와라`（SHA-256 目录树：`587640cea00a2f690a6c97005e60154d66f852ddad4bac947ec3c07fdd3d2e75`）
- **所用提供程序:** `rea-hwa` MCP（`REA 7.0.0`、Ghidra `12.2`、JDK `25.0.5`）

## 1. `Game.exe` (PE32 / x86)
- **SHA-256:** `771017ca0f9d18978a906d00cd4236c8e9f974f3c7388173492ed8f92901a7e8`
- **大小 / ImageBase:** `135,168 bytes` / `0x400000`
- **段（6 个）:** `Headers`、`.text`（`28,672B`）、`.rdata`（`12,288B`）、`.data`（`8,192B`）、`.rsrc`（`86,016B`）、`tdb`（`4,096B`）
- **Ghidra 12.2 清单:** 已识别函数 **275 个**，已定义字符串 **200 个**
- **PE 导入 (`inspect_pe_imports`):** 4 个 DLL（`KERNEL32.dll`、`USER32.dll`、`GDI32.dll`、`ADVAPI32.dll`），共 93 个 API（`imphash`：`34672f4408b7cd5c5f10d52dae16eaac`）
- **主要 RGSS 符号字符串 (`search_strings`):**
  - `0x4081bc`: `Software\Enterbrain\RGSS2\RTP`
  - `0x408200`: `RGSSSetupFonts`, `RGSSSetupRTP`, `RGSSEval`, `RGSSGameMain`, `RGSSFinalize`, `RGSSInitialize2`
  - `0x408300`: `RGSS Player` / `0x420dc0`: `RGSS2 Player`
- **入口 (`entry` @ `0x402004`):** 标准 RPG Maker VX 启动器，调用 `___tmainCRTStartup`（`0x401e24`）后读取 `Game.ini` 并动态加载 `RGSS202E.dll`（`LoadLibraryW`/`GetProcAddress`）。

## 2. `RGSS202E.dll` (PE32 / x86)
- **SHA-256:** `3f8ec6209a117ad6ec24eb748b20631b1b09ee65566e2b98fbe5a7021967e40a`
- **大小 / ImageBase:** `852,480 bytes` / `0x10000000`
- **导出 (`inspect_native_exports`):** 共 **69 个**（`RGSSInitialize2`、`RGSSGameMain`、`RGSSEval`、`RGSSAudioInitialize`、`RGSSGetStringUTF8`/`ACP`/`UTF16`、Ruby 正则表达式/编码函数等）
- **加壳状态:** `kernel32.dll` 导入被缩减为 `GetProcAddress`、`GetModuleHandleA`、`LoadLibraryA` 存根，且资源范围（`RVA 0x1c0368`）未由文件后备的可执行压缩（加壳）二进制文件。

## 3. `Game.rgss2a` (`RGSSAD\x00\x01`)
- **大小:** `49,416,885 bytes`（原版）
- **加密方式:** 标准 `RGSSAD\x00\x01`（初始密钥 `0xDEADCAFE`，LCG `key = key * 7 + 3`）
- **包含资源:** 共 **358 个**（`Data\*.rvdata` 85 个、`Graphics\*`、`Audio\*`）

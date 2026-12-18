[한국어](../docs/REA_ANALYSIS.md) · [English](REA_ANALYSIS.md) · [日本語](../docs-ja/REA_ANALYSIS.md) · [简体中文](../docs-zh-CN/REA_ANALYSIS.md)

> This is a translation of the Korean document.

# REA (`rea-hwa`) Static Analysis Report

- **Analysis Target:** `H:\청년이여 그곳을 나와라` (SHA-256 directory tree: `587640cea00a2f690a6c97005e60154d66f852ddad4bac947ec3c07fdd3d2e75`)
- **Provider Used:** `rea-hwa` MCP (`REA 7.0.0`, Ghidra `12.2`, JDK `25.0.5`)

## 1. `Game.exe` (PE32 / x86)
- **SHA-256:** `771017ca0f9d18978a906d00cd4236c8e9f974f3c7388173492ed8f92901a7e8`
- **Size / ImageBase:** `135,168 bytes` / `0x400000`
- **Segments (6):** `Headers`, `.text` (`28,672B`), `.rdata` (`12,288B`), `.data` (`8,192B`), `.rsrc` (`86,016B`), `tdb` (`4,096B`)
- **Ghidra 12.2 Inventory:** **275** identified functions, **200** defined strings
- **PE Imports (`inspect_pe_imports`):** 4 DLLs (`KERNEL32.dll`, `USER32.dll`, `GDI32.dll`, `ADVAPI32.dll`), 93 APIs total (`imphash`: `34672f4408b7cd5c5f10d52dae16eaac`)
- **Key RGSS Symbol Strings (`search_strings`):**
  - `0x4081bc`: `Software\Enterbrain\RGSS2\RTP`
  - `0x408200`: `RGSSSetupFonts`, `RGSSSetupRTP`, `RGSSEval`, `RGSSGameMain`, `RGSSFinalize`, `RGSSInitialize2`
  - `0x408300`: `RGSS Player` / `0x420dc0`: `RGSS2 Player`
- **Entry (`entry` @ `0x402004`):** Standard RPG Maker VX launcher that calls `___tmainCRTStartup` (`0x401e24`), reads `Game.ini`, and dynamically loads `RGSS202E.dll` (`LoadLibraryW`/`GetProcAddress`).

## 2. `RGSS202E.dll` (PE32 / x86)
- **SHA-256:** `3f8ec6209a117ad6ec24eb748b20631b1b09ee65566e2b98fbe5a7021967e40a`
- **Size / ImageBase:** `852,480 bytes` / `0x10000000`
- **Exports (`inspect_native_exports`):** **69** total (`RGSSInitialize2`, `RGSSGameMain`, `RGSSEval`, `RGSSAudioInitialize`, `RGSSGetStringUTF8`/`ACP`/`UTF16`, Ruby regex/encoding functions, etc.)
- **Packing Status:** Executable-compressed (packed) binary whose `kernel32.dll` imports are reduced to `GetProcAddress`, `GetModuleHandleA`, and `LoadLibraryA` stubs, and whose resource range (`RVA 0x1c0368`) is not file-backed.

## 3. `Game.rgss2a` (`RGSSAD\x00\x01`)
- **Size:** `49,416,885 bytes` (original)
- **Encryption Scheme:** Standard `RGSSAD\x00\x01` (initial key `0xDEADCAFE`, LCG `key = key * 7 + 3`)
- **Contained Resources:** **358** total (`Data\*.rvdata` 85, `Graphics\*`, `Audio\*`)

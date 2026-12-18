[한국어](REA_ANALYSIS.md) · [English](../docs-en/REA_ANALYSIS.md) · [日本語](../docs-ja/REA_ANALYSIS.md) · [简体中文](../docs-zh-CN/REA_ANALYSIS.md)

# REA (`rea-hwa`) 정적 분석 보고서

- **분석 대상:** `H:\청년이여 그곳을 나와라` (SHA-256 디렉터리 트리: `587640cea00a2f690a6c97005e60154d66f852ddad4bac947ec3c07fdd3d2e75`)
- **사용 프로바이더:** `rea-hwa` MCP (`REA 7.0.0`, Ghidra `12.2`, JDK `25.0.5`)

## 1. `Game.exe` (PE32 / x86)
- **SHA-256:** `771017ca0f9d18978a906d00cd4236c8e9f974f3c7388173492ed8f92901a7e8`
- **크기 / ImageBase:** `135,168 bytes` / `0x400000`
- **세그먼트 (6개):** `Headers`, `.text` (`28,672B`), `.rdata` (`12,288B`), `.data` (`8,192B`), `.rsrc` (`86,016B`), `tdb` (`4,096B`)
- **Ghidra 12.2 인벤토리:** 식별 함수 **275개**, 정의 문자열 **200개**
- **PE 임포트 (`inspect_pe_imports`):** 4개 DLL(`KERNEL32.dll`, `USER32.dll`, `GDI32.dll`, `ADVAPI32.dll`), 총 93개 API (`imphash`: `34672f4408b7cd5c5f10d52dae16eaac`)
- **주요 RGSS 심볼 문자열 (`search_strings`):**
  - `0x4081bc`: `Software\Enterbrain\RGSS2\RTP`
  - `0x408200`: `RGSSSetupFonts`, `RGSSSetupRTP`, `RGSSEval`, `RGSSGameMain`, `RGSSFinalize`, `RGSSInitialize2`
  - `0x408300`: `RGSS Player` / `0x420dc0`: `RGSS2 Player`
- **엔트리 (`entry` @ `0x402004`):** `___tmainCRTStartup` (`0x401e24`) 호출 후 `Game.ini`를 읽어 `RGSS202E.dll`을 동적 로드(`LoadLibraryW`/`GetProcAddress`)하는 표준 RPG Maker VX 런처.

## 2. `RGSS202E.dll` (PE32 / x86)
- **SHA-256:** `3f8ec6209a117ad6ec24eb748b20631b1b09ee65566e2b98fbe5a7021967e40a`
- **크기 / ImageBase:** `852,480 bytes` / `0x10000000`
- **익스포트 (`inspect_native_exports`):** 총 **69개** (`RGSSInitialize2`, `RGSSGameMain`, `RGSSEval`, `RGSSAudioInitialize`, `RGSSGetStringUTF8`/`ACP`/`UTF16`, Ruby 정규식/인코딩 함수 등)
- **패킹 상태:** `kernel32.dll` 임포트가 `GetProcAddress`, `GetModuleHandleA`, `LoadLibraryA` 스텁으로 축약되어 있고 리소스 범위(`RVA 0x1c0368`)가 파일 백업되지 않은 실행 압축(패킹) 바이너리.

## 3. `Game.rgss2a` (`RGSSAD\x00\x01`)
- **크기:** `49,416,885 bytes` (원본)
- **암호화 방식:** 표준 `RGSSAD\x00\x01` (초기 키 `0xDEADCAFE`, LCG `key = key * 7 + 3`)
- **포함 리소스:** 총 **358개** (`Data\*.rvdata` 85개, `Graphics\*`, `Audio\*`)

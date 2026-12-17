[한국어](README.md) · [English](README.en.md) · [日本語](README.ja.md) · [简体中文](README.zh-CN.md)

# 청년이여 그곳을 나와라 — RGSS2 ModLoader v2.1 (MelonLoader Style + Native SEH Core) & REA Analysis

RPG Maker VX (`RGSS202E.dll`, x86) 기반 인디 게임 **《청년이여 그곳을 나와라》 (v2.0.2)**용 모드로더(MelonLoader 스타일 콘솔 + Native x86 DLL 로더 + Ruby 모드 로더), 스토리 스킵, `hwa key` 설정 로더, 벽 트랩 무효화 모드 및 REA 정적 분석 아카이브입니다.

## 주요 기능
- **MelonLoader 스타일 컬러 콘솔 (`ModLoader::Console`):**
  - 게임 실행과 동시에 전용 콘솔 창(`AllocConsole` + `WriteConsoleW` UTF-16LE 한글 지원)이 함께 실행되며, 타임스탬프·태그별 색상 로그와 게임 루트 `log\latest.log`(이전 실행 로그는 `log\log-hwa\`에 최대 10개 자동 보관) 동시 기록을 제공합니다.
- **Native x86 DLL 코어 & 로더 (`CheongnyeonCore.dll` + `ModLoader.load_dlls`):**
  - `Mods\*.dll` 및 `Mods\*\*.dll`을 자동 스캔하여 PE 아키텍처(x86/x64/.NET)를 사전 검증한 뒤 `LoadLibraryExW(LOAD_WITH_ALTERED_SEARCH_PATH)`로 서브폴더 의존 DLL까지 안전하게 로드합니다.
  - **SEH 크래시 격리(`__try / __except`):** 사용자 DLL 내부에서 `0xC0000005` 등 네이티브 예외가 발생해도 게임이 종료되지 않고, 예외 코드를 로그에 기록한 뒤 해당 DLL만 자동 비활성화(`[FAULTED/DISABLED]`)합니다.
  - **`CheongnyeonHostAPI` (`Mod_Init(const CheongnyeonHostAPI* host)`):** `hGameExe`, `hRgssDll`, `get_game_hwnd`, 스레드 안전 `log_info/warn/error`, `eval_ruby`(`RGSSEval`), `get_rgss_export`, `patch_memory`(`VirtualProtect` + `FlushInstructionCache`), `hook_iat`(PE IAT 후킹), `find_pattern`(AoB 스캐너)을 기본 제공합니다.
  - 선택적 라이프사이클 콜백(`Mod_GetInfo`, `Mod_Init`, `Mod_OnLoad`, `Mod_OnUpdate`, `Mod_OnMapLoad`, `Mod_OnUnload`)을 단일 네이티브 디스패치(`Core_Dispatch*`)로 고속 호출합니다.
  - [`native_sdk/`](native_sdk/)에 코어 소스(`cheongnyeon_core.c`), SDK 헤더(`cheongnyeon_mod_sdk.h`), 샘플 DLL(`sample_mod.c`), x86 빌드 스크립트(`build_sample.bat`)를 제공합니다.
- **후킹 레퍼런스 자동 덤퍼 (`Mods/05_hook_dumper.rb` — Unity `Assembly-CSharp` / `dump.cs` 대응):**
  - `hwa key\config.txt`에서 `dump_hooks = true`로 저장하면 약 0.2초 만에 게임 폴더 내 `HookDump\`(`Mods\` 옆)에 아래 레퍼런스를 자동 생성합니다(원본 게임 데이터 보호를 위해 `.gitignore`로 Git 추적 제외).
    - `RGSS_Reference.rb` : 런타임 전체 클래스·모듈(232개)과 싱글톤/인스턴스 메서드·파라미터 개수 덤프
    - `Scripts_Source/` + `Scripts_Index.txt` : 게임 내장 `scripts.rvdata` 109개 섹션 전체 소스 추출
    - `Maps_And_CommonEvents.txt` : 전 맵(73개)·커먼 이벤트(8개)·`$game_switches`/`$game_variables` ID-이름표
    - `Audio_And_BGM.txt` : `Audio/BGM·BGS·ME·SE` 전체 파일 목록 및 맵·이벤트별 재생 BGM 매핑표
    - `Hookable_Summary.md` : 주요 후킹 포인트 및 Ruby/DLL 콜백 치트시트
- **창 크기 실시간 조절 (`Mods/04_window_resize.rb`):**
  - 기본 544×416 고정 창 제한을 해제해 마우스 드래그 리사이즈 및 최대화 버튼을 활성화합니다.
  - 단축키 없이 `hwa key\config.txt`의 `window_width`, `window_height`, `window_resizable`, `window_borderless`를 수정·저장하면 게임 실행 중에도 즉시 해상도가 변경됩니다(예: `1280×720`, `1280×729`, `1920×1080` 등 자유 입력).
- **스토리 스킵 (`Mods/03_story_skip.rb`):**
  - `hwa key\config.txt`의 `story_skip = true / false`를 수정·저장하면 게임 중에도 실시간으로 대화창과 컷신 대기/페이드/색조/플래시/쉐이크를 즉시 스킵합니다.
  - 선택지(`102`), 숫자 입력(`103`), 타이틀 맵(`Map001`) 및 병렬 처리 타이머 이벤트는 건드리지 않아 진행이 꼬이지 않으며, 스킵된 대사는 콘솔에 `[SKIP]` 로그로 남습니다.
- **`hwa key` 실시간 텍스트 설정 (`hwa key\config.txt` — 저장 시 자동 핫리로드):**
  - `console = true` : MelonLoader 스타일 콘솔 창 표시 여부 (실시간 표시/숨김)
  - `window_width = 1280` / `window_height = 720` / `window_resizable = true` / `window_borderless = false` : 창 해상도·리사이즈·테두리 없는 전체화면 (`0`이면 기본 544×416)
  - `story_skip = false` : 스토리/대화/컷신 자동 스킵
  - `wall_trap_off = true` : 벽 관련 트랩 무효화 (`Map002`, `Map006`, `Map059` 등 31개 이벤트)
  - `all_trap_god = false` : 전체 트랩 무적 (모든 `gameover*` 픽처 및 타이틀 복귀 차단)
  - `speed_boost = false` : 이동 속도 2배
  - `warp_map_id = 0` : 새 게임 시작 시 특정 층으로 워프 (`0`=기본, `2`=7층, `14`=6층, `19`=5층, `27`=4층, `34`=3층, `45`=2층, `56`=1층)
  - `dump_hooks = false` : `true` 저장 시 게임 폴더 내 `HookDump\`에 후킹 레퍼런스(`RGSS_Reference.rb`, `Scripts_Source/`, 스위치/변수표) 즉시 생성
- **원작 버그 수정 (`Mods/01_title_visibility_fix.rb`):**
  - `Section097 (OW_MAP_TITLE)`에서 세이브 파일(`Save1.rvdata`)이 없을 때 `이어하기` 선택 시 발생하던 `ENOENT` 크래시 방지
  - 타이틀 맵(`Map001`) 상단에 `hwa key` 상태·스토리 스킵 단축키·DLL 로드 수 HUD 표시

## 빌드 및 배포
```bat
REM 1) (선택) 샘플 Native x86 DLL 빌드 (Visual Studio C++ x86 도구 필요)
native_sdk\build_sample.bat

REM 2) Mods\*.rb 및 Mods\*.dll을 게임 폴더로 배포
deploy.bat
```

## 문서
- [AGENTS.md](AGENTS.md) — 프로젝트 인수인계·아키텍처·실패 이력
- [docs/REA_ANALYSIS.md](docs/REA_ANALYSIS.md) — `rea-hwa` + Ghidra 12.2 정적 분석 결과
- [docs/TRAPS_ANALYSIS.md](docs/TRAPS_ANALYSIS.md) — 전 층(7층~1층) 트랩·커먼 이벤트 분석

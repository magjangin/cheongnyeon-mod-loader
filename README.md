# 청년이여 그곳을 나와라 — RGSS2 ModLoader v2.0 (MelonLoader Style) & REA Analysis

RPG Maker VX (`RGSS202E.dll`, x86) 기반 인디 게임 **《청년이여 그곳을 나와라》 (v2.0.2)**용 모드로더(MelonLoader 스타일 콘솔 + Native x86 DLL 로더 + Ruby 모드 로더), 스토리 스킵, `hwa key` 설정 로더, 벽 트랩 무효화 모드 및 REA 정적 분석 아카이브입니다.

## 주요 기능
- **MelonLoader 스타일 컬러 콘솔 (`ModLoader::Console`):**
  - 게임 실행과 동시에 전용 콘솔 창(`AllocConsole` + `WriteConsoleW` UTF-16LE 한글 지원)이 함께 실행되며, 타임스탬프·태그별 색상 로그와 `Mods\modloader.log` 동시 기록을 제공합니다.
- **Native x86 DLL 로더 (`ModLoader.load_dlls`):**
  - `Mods\*.dll` 및 `Mods\*\*.dll`을 자동 스캔하여 PE 아키텍처(x86/x64/.NET)를 사전 검증한 뒤 `LoadLibraryW`로 로드합니다.
  - 선택적 라이프사이클 콜백(`Mod_GetInfo`, `Mod_OnLoad`, `Mod_OnUpdate`, `Mod_OnMapLoad`, `Mod_OnUnload`)을 자동 바인딩하여 호출합니다.
  - [`native_sdk/`](native_sdk/)에 C/C++ 헤더(`cheongnyeon_mod_sdk.h`), 샘플 DLL 소스(`sample_mod.c`), x86 빌드 스크립트(`build_sample.bat`)를 제공합니다.
- **창 크기 자유 조절 (`Mods/04_window_resize.rb`):**
  - 기본 544×416 고정 창 제한을 해제해 마우스 드래그 리사이즈 및 최대화 버튼을 활성화하고, `1280×720` 등 원하는 해상도(`hwa key\config.txt`의 `window_width`, `window_height`, `window_resizable`)로 클라이언트 영역을 자동 스케일링합니다.
  - 인게임 **`F7`**: 해상도 프리셋 순환 (`544×416` → `816×624` → `1088×832` → `1280×720` → `1600×900` → `1920×1080`)
  - 인게임 **`F11`**: 테두리 없는 전체화면(Borderless Fullscreen) 토글
- **스토리 스킵 (`Mods/03_story_skip.rb`):**
  - `hwa key\config.txt`의 `story_skip = true` 또는 인게임 **`Ctrl` 홀드**(누르는 동안 스킵) / **`F6` 토글**(ON/OFF)로 대화창과 컷신 대기/페이드/색조/플래시/쉐이크를 즉시 스킵합니다.
  - 선택지(`102`), 숫자 입력(`103`), 타이틀 맵(`Map001`) 및 병렬 처리 타이머 이벤트는 건드리지 않아 진행이 꼬이지 않으며, 스킵된 대사는 콘솔에 `[SKIP]` 로그로 남습니다.
- **`hwa key` 텍스트 설정 (`hwa key\config.txt`):**
  - `console = true` : MelonLoader 스타일 콘솔 창 표시 여부
  - `window_width = 1280` / `window_height = 720` / `window_resizable = true` : 시작 창 해상도 및 마우스 리사이즈 허용 (`0`이면 기본 544×416)
  - `story_skip = false` : 스토리/대화/컷신 자동 스킵
  - `wall_trap_off = true` : 벽 관련 트랩 무효화 (`Map002`, `Map006`, `Map059` 등 31개 이벤트)
  - `all_trap_god = false` : 전체 트랩 무적 (모든 `gameover*` 픽처 및 타이틀 복귀 차단)
  - `speed_boost = false` : 이동 속도 2배
  - `warp_map_id = 0` : 새 게임 시작 시 특정 층으로 워프 (`0`=기본, `2`=7층, `14`=6층, `19`=5층, `27`=4층, `34`=3층, `45`=2층, `56`=1층)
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

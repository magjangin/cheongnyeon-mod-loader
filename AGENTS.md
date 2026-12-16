# AGENTS.md — 청년이여 그곳을 나와라 RGSS2 ModLoader v2.1

## 1. 대상 게임 및 버전 정보
- **게임명:** 청년이여 그곳을 나와라 (제작: 275, v2.0.2, 인디사이드 `Completed_game/1382189`)
- **설치 경로:** `H:\청년이여 그곳을 나와라`
- **엔진 / 런타임:** RPG Maker VX (`RGSS202E.dll`, Ruby 1.8.1, Win32 x86)
- **원본 백업:**
  - `H:\청년이여 그곳을 나와라\Game.rgss2a.bak` (원본 아카이브, `49,416,885 bytes`)
  - `H:\청년이여 그곳을 나와라\Game.ini.bak` (원본 CP949 INI)

## 2. 아키텍처 및 데이터 경로
- **아카이브:** `Game.rgss2a` (`RGSSAD\x00\x01`, 초기 키 `0xDEADCAFE`, 총 358개 파일 패킹)
- **모드로더 주입 (`v2.1.0`):** `Data\scripts.rvdata`의 `Main` 직전(`index 106`)에 `ModLoader` 모듈 주입
  - **MelonLoader 스타일 콘솔 (`ModLoader::Console`):** `AllocConsole` + `SetConsoleOutputCP(65001)` + `MultiByteToWideChar` + `WriteConsoleW`로 한글 100% 무손실 컬러 콘솔 출력 (`hwa key\config.txt`의 `console = false`로 비활성화 가능)
  - **Ruby 모드 로드:** `H:\청년이여 그곳을 나와라\Mods\*.rb` 및 `Mods\*\init.rb`
  - **Native x86 DLL 코어 (`CheongnyeonCore.dll`):** 게임 루트에 배치되어 `Mods\*.dll`, `Mods\*\*.dll`을 `LOAD_WITH_ALTERED_SEARCH_PATH`로 로드하고, 모든 콜백(`Mod_GetInfo`, `Mod_Init`, `Mod_OnLoad`, `Mod_OnUpdate`, `Mod_OnMapLoad`, `Mod_OnUnload`)을 **SEH(`__try/__except`) 크래시 격리** 하에 실행. `CheongnyeonHostAPI`로 `eval_ruby`(`RGSSEval`), `hook_iat`, `patch_memory`, `find_pattern`, `get_rgss_export`, 스레드 안전 로깅 제공.
  - **로그:** 콘솔 창 + 게임 루트 `log\latest.log` 동시 기록 (이전 로그는 `log\log-hwa\modloader_YYYYMMDD_HHMMSS.log`로 최대 10개 자동 로테이션)
- **사용자 설정:** `H:\청년이여 그곳을 나와라\hwa key\config.txt` (신규 키 자동 보완, `*.txt` 전체 로드)
- **네이티브 SDK:** `native_sdk\cheongnyeon_core.c`, `cheongnyeon_mod_sdk.h`, `sample_mod.c`, `build_sample.bat` → `CheongnyeonCore.dll` & `Mods\SampleNativeMod.dll` (x86)

## 3. 설계 의도 (Rationale)
- 게임 데이터(`Game.rgss2a`)를 매번 언팩·리팩하지 않고 `.rb` 및 `.dll` 파일만으로 기능을 추가/수정할 수 있도록 MelonLoader 스타일 로더를 내장함.
- Ruby 1.8.1은 `String#encode`가 없으므로 Win32 `MultiByteToWideChar(65001, ...)` + `WriteConsoleW`/`SetConsoleTitleW`/`LoadLibraryW`를 직접 사용해 한글 경로(`H:\청년이여 그곳을 나와라`)와 콘솔 한글 출력을 완벽하게 지원함.
- 스토리 스킵(`03_story_skip.rb`)은 포그라운드(`@main`) 인터프리터만 대상으로 하고 선택지(`102`)/숫자입력(`103`)/타이틀(`Map001`)/병렬 이벤트(`!@main`, `CE007 클리어 시간` 등)는 보호하여 진행 불가나 타이머 폭주를 방지함.

## 4. 핵심 훅 및 트랩 구조
- `ModLoader::Console` / `ModLoader.load_dlls` (`tools/install_modloader.py` → `Data\scripts.rvdata`): `Scene_Base#update` (`OnUpdate`), `Game_Map#setup` (`OnMapLoad`), `at_exit` (`OnUnload`)에 DLL 콜백 연결
- `HwaKeyConfig` (`Mods/00_hwa_key_config.rb`): `hwa key\*.txt` 파싱 및 `Graphics.update` 기반 약 0.3초 주기 mtime/size 감시로 **실시간 핫리로드**(`HwaKeyConfig.on_reload`) 지원 (`console`, `window_width`, `window_height`, `window_resizable`, `window_borderless`, `story_skip`, `wall_trap_off`, `all_trap_god`, `speed_boost`, `warp_map_id`)
- `Scene_Map#do_load_game` / `refresh_mod_badge` (`Mods/01_title_visibility_fix.rb`): `Save#{file_id}.rvdata` 부재 시 크래시 방지 및 타이틀 상단 HUD 실시간 갱신
- `Game_Map#setup` / `Game_Interpreter#command_231, 354` (`Mods/02_wall_trap_disabler.rb`): 벽 트랩 무효화 및 전체 트랩 무적
- `StorySkip` / `Game_Interpreter#command_101, 221..225, 230` / `Window_Message#update` (`Mods/03_story_skip.rb`): 단축키 없이 `hwa key`의 `story_skip` 실시간 연동
- `WindowResize` / `Graphics.update` (`Mods/04_window_resize.rb`): `hwa key` 변경 감지 시 `WS_THICKFRAME | WS_MAXIMIZEBOX`, `AdjustWindowRectEx`, `SetWindowPos`로 창 해상도·보더리스 전체화면 실시간 반영
- `HookDumper` (`Mods/05_hook_dumper.rb`): `hwa key`의 `dump_hooks = true` 저장 시 로컬 게임 폴더 루트 `HookDump\`(`Mods\` 옆)에 `RGSS_Reference.rb`(클래스/모듈 시그니처), `Scripts_Source/`(92개 스크립트), `Maps_And_CommonEvents.txt`(맵·커먼이벤트·스위치·변수표), `Audio_And_BGM.txt`(BGM·오디오 파일 목록 및 맵/이벤트별 BGM 매핑), `Hookable_Summary.md` 자동 생성 (`.gitignore` 제외)

## 5. 실패 이력 (Dead Ends & Pitfalls)
1. **Windows `ACP=65001` (UTF-8 Beta)에서 `Game.ini` 제목 깨짐:** 원본 `Game.ini`가 `CP949`로 인코딩되어 있어 창 제목이 깨졌음 → `Game.ini`를 `UTF-8`로 변환해 해결.
2. **Ruby 1.8.1 호환성 (`NoMethodError: start_with?` / `end_with?` / `bytesize`):** `RGSS202E.dll` 내장 Ruby 1.8.1에서는 미지원 → 정규식과 `String#size` 사용.
3. **타이틀 맵(`OW_MAP_TITLE`, `Section097`) `Save1.rvdata` 크래시:** `FileTest.exist?` 검사 없이 `File.open` 호출 → `01_title_visibility_fix.rb`에서 사전 체크 추가.
4. **`deploy.bat` UTF-8 + LF 줄바꿈 시 `cmd.exe` 파싱 깨짐:** `chcp 65001`과 LF 줄바꿈이 만나면 다음 줄 앞바이트가 잘리는 `cmd.exe` 버그 → 순수 ASCII 1줄 래퍼(`deploy.bat`)에서 `tools/deploy.py`를 호출하도록 변경해 해결.
5. **x86 `__stdcall` 익스포트 네임 맹글링:** MSVC `/LD` 기본 빌드 시 `__stdcall` 함수가 `_Mod_OnLoad@0`로 맹글링됨 → `.def` 파일(`sample_mod.def`)로 unmangled C 심볼 익스포트하여 `GetProcAddress`/`Win32API`와 정확히 일치시킴.
6. **`Main` 이전 `SetWindowPos` 호출 시 RGSS2 조기 종료:** `ModLoader.load_all` 단계에서 `SetWindowPos`를 바로 호출하면 RGSS2 창 초기화 완료 전이라 프로세스가 종료됨 → `Graphics.update` 첫 프레임에서 지연 적용(`apply_initial`)하여 `1280×720` 전체 화면 스케일링 안정화.

## 6. 빌드 및 배포
- 샘플 Native x86 DLL 빌드: `native_sdk\build_sample.bat` (Visual Studio C++ x86 `vcvars32.bat` 사용)
- 모드 배포: `deploy.bat` (`tools\deploy.py` 실행 → `Mods\*.rb` 및 `Mods\*.dll`을 `H:\청년이여 그곳을 나와라\Mods\`로 복사)
- `Game.rgss2a` 재주입이 필요할 경우: `python tools\install_modloader.py` 후 `python tools\repack_rgss2a.py` 실행

# AGENTS.md — 청년이여 그곳을 나와라 RGSS2 ModLoader

## 1. 대상 게임 및 버전 정보
- **게임명:** 청년이여 그곳을 나와라 (제작: 275, v2.0.2, 인디사이드 `Completed_game/1382189`)
- **설치 경로:** `H:\청년이여 그곳을 나와라`
- **엔진 / 런타임:** RPG Maker VX (`RGSS202E.dll`, Ruby 1.8.1)
- **원본 백업:**
  - `H:\청년이여 그곳을 나와라\Game.rgss2a.bak` (원본 아카이브, `49,416,885 bytes`)
  - `H:\청년이여 그곳을 나와라\Game.ini.bak` (원본 CP949 INI)

## 2. 아키텍처 및 데이터 경로
- **아카이브:** `Game.rgss2a` (`RGSSAD\x00\x01`, 초기 키 `0xDEADCAFE`, 총 358개 파일 패킹)
- **모드로더 주입:** `Data\scripts.rvdata`의 `Main` 직전(`index 106`)에 `ModLoader` 모듈 주입
- **런타임 모드 로드:** `H:\청년이여 그곳을 나와라\Mods\*.rb` → 로그 `Mods\modloader.log`
- **사용자 설정:** `H:\청년이여 그곳을 나와라\hwa key\config.txt` (미존재 시 자동 생성, `*.txt` 전체 로드)

## 3. 설계 의도 (Rationale)
- 게임 데이터(`Game.rgss2a`)를 매번 언팩·리팩하지 않고 `.rb` 파일만으로 기능을 추가/수정할 수 있도록 `ModLoader`를 내장함.
- 단축키(`F9` 등) 대신 직관적인 텍스트 설정 폴더(`hwa key\config.txt`) 방식으로 제어.
- 벽 트랩 무효화는 1차 정적 패치(`Map002`, `Map006`, `Map059`)와 런타임 후킹(`02_wall_trap_disabler.rb`)을 모두 지원하며, `config.txt`로 켜고 끌 수 있음.

## 4. 핵심 훅 및 트랩 구조
- `HwaKeyConfig.load_all` (`Mods/00_hwa_key_config.rb`): `hwa key\*.txt` 파싱 (`wall_trap_off`, `all_trap_god`, `speed_boost`, `warp_map_id`)
- `Scene_Map#do_load_game` (`Mods/01_title_visibility_fix.rb`): `Save#{file_id}.rvdata` 부재 시 크래시 방지
- `Game_Map#setup` (`Mods/02_wall_trap_disabler.rb`): 이름에 `"벽"`이 포함되고 `gameover*` 픽처(`code 231`)가 있는 이벤트 페이지의 트리거와 명령을 런타임 무효화
- `Game_Interpreter#command_231` / `command_354`: `all_trap_god` 활성화 시 `gameover*` 픽처 표시 및 타이틀 복귀 차단

## 5. 실패 이력 (Dead Ends & Pitfalls)
1. **Windows `ACP=65001` (UTF-8 Beta)에서 `Game.ini` 제목 깨짐:** 원본 `Game.ini`가 `CP949`로 인코딩되어 있어 창 제목이 `û || И`로 깨졌음 → `Game.ini`를 `UTF-8`로 변환해 해결.
2. **Ruby 1.8.1 호환성 (`NoMethodError: start_with?`):** `RGSS202E.dll` 내장 Ruby는 1.8.1이므로 `String#start_with?` 미지원 → 정규식 `line =~ /\A(?:#|;|\/\/)/`으로 대체.
3. **타이틀 맵(`OW_MAP_TITLE`, `Section097`) `Save1.rvdata` 크래시:** 원작 커스텀 타이틀 스크립트가 `FileTest.exist?` 검사 없이 `File.open("Save#{file_id}.rvdata")`를 호출해 세이브 없이 `이어하기` 시 크래시 발생 → `01_title_visibility_fix.rb`에서 사전 존재 체크 추가.

## 6. 빌드 및 배포
- `deploy.bat` 실행 → `Mods\*.rb`를 `H:\청년이여 그곳을 나와라\Mods\`로 복사
- `Game.rgss2a` 재주입이 필요할 경우 `tools\install_modloader.py` 및 `tools\repack_rgss2a.py` 사용

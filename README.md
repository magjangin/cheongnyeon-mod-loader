# 청년이여 그곳을 나와라 — RGSS2 ModLoader & REA Analysis

RPG Maker VX (`RGSS202E.dll`) 기반 인디 게임 **《청년이여 그곳을 나와라》 (v2.0.2)**용 모드로더, `hwa key` 텍스트 설정 로더, 벽 트랩 무효화 모드 및 REA(`rea-hwa` + Ghidra 12.2) 정적 분석 아카이브입니다.

## 주요 기능
- **`ModLoader` (`Data\scripts.rvdata` 내장):** 게임 실행 시 `Mods\*.rb`를 자동 로드하고 `Mods\modloader.log`에 기록합니다.
- **`hwa key` 텍스트 설정 (`hwa key\config.txt`):** 단축키 없이 게임 폴더 내 `hwa key\*.txt`를 읽어 옵션을 적용합니다.
  - `wall_trap_off = true` : 벽 관련 트랩 무효화 (`Map002`, `Map006`, `Map059` 등 31개 이벤트)
  - `all_trap_god = false` : 전체 트랩 무적 (모든 `gameover*` 픽처 및 타이틀 복귀 차단)
  - `speed_boost = false` : 이동 속도 2배
  - `warp_map_id = 0` : 새 게임 시작 시 특정 층으로 워프 (`0`=기본, `2`=7층, `14`=6층, `19`=5층, `27`=4층, `34`=3층, `45`=2층, `56`=1층)
- **원작 버그 수정 (`01_title_visibility_fix.rb`):**
  - `Section097 (OW_MAP_TITLE)`에서 세이브 파일(`Save1.rvdata`)이 없을 때 `이어하기` 선택 시 발생하던 `ENOENT` 크래시 방지
  - 타이틀 맵(`Map001`) 상단에 `hwa key` 상태 및 조작 안내 HUD 표시

## 배포 방법
```bat
deploy.bat
```
실행 시 `Mods\*.rb`가 `H:\청년이여 그곳을 나와라\Mods\`로 복사됩니다.

## 문서
- [AGENTS.md](AGENTS.md) — 프로젝트 인수인계·아키텍처·실패 이력
- [docs/REA_ANALYSIS.md](docs/REA_ANALYSIS.md) — `rea-hwa` + Ghidra 12.2 정적 분석 결과
- [docs/TRAPS_ANALYSIS.md](docs/TRAPS_ANALYSIS.md) — 전 층(7층~1층) 트랩·커먼 이벤트 분석

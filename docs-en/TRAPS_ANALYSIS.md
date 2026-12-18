[한국어](../docs/TRAPS_ANALYSIS.md) · [English](TRAPS_ANALYSIS.md) · [日本語](../docs-ja/TRAPS_ANALYSIS.md) · [简体中文](../docs-zh-CN/TRAPS_ANALYSIS.md)

> This is a translation of the Korean document.

# All-Floor Traps & Game-Over Structure Analysis

## 1. Common Game-Over Pipeline
- Instead of the default RPG Maker VX `Game Over (353)` command or HP delta (`311`), the game uses a **custom game-over sequence**:
  1. Sound effect (`Fire2`, `Earth5`, `miss03`, etc.) and screen effects
  2. `code 231`: Displays `Graphics\Pictures\gameover1` – `gameover110` (111 images total)
  3. `code 249`: Plays `함정역브금` (trap-area BGM) + waits `560 frames`
  4. `code 354`: Returns to the title screen (`Map001`)
- **`CE008 '즉시 종료'` ("Immediate Exit", parallel process):** Immediately executes return-to-title (`354`) when a specific key is pressed.

## 2. Key Common Events (`CommonEvents.rvdata`)
- `CE001 '어둠 조정'` ("Darkness Adjustment"), `CE005 '어둠 조정2'`, `CE006 '어둠 조정3'` (parallel): Darkness/vision restriction on the 2nd and 1st floors
- `CE002 '경비 판단'` ("Guard Detection"), `CE003 '경비 판단2'`, `CE004 '경비 판단3'`: Compares 5th-floor guard coordinates (`Var 17–24`) with player coordinates (`Var 19–20`) → turns ON `Switch 51/52/58` (`플레이어 포착`, player spotted)
- `CE007 '클리어 시간'` ("Clear Time", parallel): Frame counter in `Var 45`

## 3. Trap Themes by Floor (Relative to `Map001` Title)
| Floor | Main Maps | Theme | Core Gimmick | Game-Over Pictures |
|---|---|---|---|---|
| **7F** | `Map002`–`Map007` | Simple obstacles | Instant death on contact with `다른벽` (other wall), `또다른벽2` (another wall 2), `벽` (wall), `벽2` (wall 2), `가시` (spikes, `Map004 EV002`) | `gameover1`–`11` |
| **6F** | `Map014`–`Map018`, `Map020` | Projectiles & heat | Contact with moving projectile events (`trig=2`) and heat zones | `gameover9`, `12`–`26` |
| **5F** | `Map019`, `Map021`–`Map026` | Guards | Line-of-sight tracking via `CE002–004` then pursuit on `Switch 51/52/58` (unseen guards can be assassinated) | `gameover27`–`42` |
| **4F** | `Map027`–`Map032`, `Map035`, `Map037` | High-difficulty composite | Orb gimmicks, multi-contact traps (26 triggers in `Map030`) | `gameover43`–`55` |
| **3F** | `Map034`, `Map036`, `Map038`–`Map044` | Lasers | Parallel process (`trig=4`) monitors player coordinates and fires lasers (`Fire2`) | `gameover52`–`69` |
| **2F** | `Map045`–`Map055` | Lights & darkness | `CE001/005/006` darkness limit + orb/light traps (22 in `Map048`, 21 in `Map052`) | `gameover70`–`87` |
| **1F** | `Map056`–`Map069`, `Map072` | Finale + boss | Combines traps from all floors (36 in `Map057`, 41 in `Map059`) + `수문장` (Gatekeeper) / `마스터키` (Master Key) + 3 branching endings (Normal/Bad/Hidden) | `gameover88`–`110` |

## 4. Wall Trap Removal Patch Targets (31 Events · 37 Pages)
- `Map002` (7F): `EV009`, `EV010`, `EV013`, `EV017`, `EV026`, `EV028`, `EV029` (7 pages)
- `Map006` (7F upper): `EV001`, `EV007`, `EV008`, `EV009` (4 pages)
- `Map059` (1F center): `EV004`, `EV007`, `EV010`–`EV017`, `EV019`–`EV021`, `EV023`–`EV029` (26 pages)

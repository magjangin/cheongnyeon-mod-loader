@echo off
setlocal
set "GAME_MODS=H:\청년이여 그곳을 나와라\Mods"
if not exist "%GAME_MODS%" mkdir "%GAME_MODS%"
copy /Y "%~dp0Mods\*.rb" "%GAME_MODS%\"
echo Deployed Mods\*.rb to "%GAME_MODS%"
endlocal

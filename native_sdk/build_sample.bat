@echo off
setlocal
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
if not exist "%VSWHERE%" (
    echo [ERROR] vswhere.exe not found. Install Visual Studio C++ x86 build tools.
    exit /b 1
)
for /f "usebackq tokens=*" %%i in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VSDIR=%%i"
if "%VSDIR%"=="" (
    for /f "usebackq tokens=*" %%i in (`"%VSWHERE%" -latest -products * -property installationPath`) do set "VSDIR=%%i"
)
call "%VSDIR%\VC\Auxiliary\Build\vcvars32.bat" >nul
if errorlevel 1 (
    echo [ERROR] Failed to initialize x86 VC build environment.
    exit /b 1
)
cd /d "%~dp0"

echo [1/2] Building CheongnyeonCore.dll (x86)...
cl /nologo /O2 /MT /LD cheongnyeon_core.c /Fe:"..\CheongnyeonCore.dll" /link /DEF:cheongnyeon_core.def /OUT:"..\CheongnyeonCore.dll" user32.lib
if errorlevel 1 exit /b 1
del /q cheongnyeon_core.obj ..\CheongnyeonCore.lib ..\CheongnyeonCore.exp 2>nul

echo [2/2] Building SampleNativeMod.dll (x86)...
cl /nologo /O2 /MT /LD sample_mod.c /Fe:"..\Mods\SampleNativeMod.dll" /link /DEF:sample_mod.def /OUT:"..\Mods\SampleNativeMod.dll"
if errorlevel 1 exit /b 1
del /q sample_mod.obj ..\Mods\SampleNativeMod.lib ..\Mods\SampleNativeMod.exp 2>nul

echo [OK] Built CheongnyeonCore.dll and Mods\SampleNativeMod.dll (x86)
endlocal

@echo off
rem Unpack S.T.A.L.K.E.R. 2 saves (Oodle Kraken) for analysis.
rem   stalker2-unpack.bat        - AnalyticsData, CampaignsSave and the 5 newest saves from Data
rem   stalker2-unpack.bat all    - all saves from Data
rem Needs: curl and tar (Windows 10+), Visual Studio / Build Tools with C++ (or g++ in PATH).
rem s2unpack.cpp must lie next to this file. Output: %USERPROFILE%\Downloads\saves\stalker2-unpacked
setlocal EnableExtensions EnableDelayedExpansion

set "HERE=%~dp0"
set "SAVES=%LOCALAPPDATA%\Stalker2\Saved\STEAM\SaveGames"
set "OUT=%USERPROFILE%\Downloads\saves\stalker2-unpacked"
set "WORK=%HERE%ooz-build"
set "EXE=%WORK%\s2unpack.exe"
set "COUNT=5"
if /i "%~1"=="all" set "COUNT=100000"

if not exist "%SAVES%\CampaignsSave.sav" goto :nosaves
if not exist "%HERE%s2unpack.cpp" goto :nocpp
if exist "%EXE%" goto :run

rem ---------- 1. ooz sources ----------
if not exist "%WORK%" mkdir "%WORK%"
call :findsrc
if defined SRC goto :build
echo Downloading ooz from GitHub...
curl -L --fail -o "%WORK%\ooz.zip" "https://github.com/powzix/ooz/archive/HEAD.zip"
if errorlevel 1 goto :fail
tar -xf "%WORK%\ooz.zip" -C "%WORK%"
if errorlevel 1 goto :fail
call :findsrc
if not defined SRC goto :fail

rem ---------- 2. build ----------
:build
echo ooz sources: "%SRC%"
set "VSWHERE=%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe"
set "VS="
if not exist "%VSWHERE%" goto :gcc
for /f "usebackq delims=" %%I in (`"%VSWHERE%" -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath`) do set "VS=%%I"
if not defined VS goto :gcc
echo Building with MSVC: "%VS%"
call "%VS%\VC\Auxiliary\Build\vcvars64.bat" >nul
if errorlevel 1 goto :gcc
pushd "%SRC%"
rem only the decoder part of kraken.cpp is needed (its command-line part does not build with current compilers)
powershell -NoProfile -Command "$l = Get-Content 'kraken.cpp'; $i = [array]::IndexOf($l, '// The decompressor will write outside of the target buffer.'); if ($i -lt 1) { exit 1 }; $l[0..($i-1)] | Set-Content -Encoding ascii 'kraken_dec.cpp'"
if errorlevel 1 goto :buildfail
cl /nologo /O2 /EHsc /w "%HERE%s2unpack.cpp" kraken_dec.cpp bitknit.cpp lzna.cpp /Fe:"%EXE%"
if errorlevel 1 goto :buildfail
popd
goto :run

:gcc
where g++ >nul 2>nul
if errorlevel 1 goto :nocompiler
echo Building with g++
pushd "%SRC%"
rem only the decoder part of kraken.cpp is needed (its command-line part does not build with current compilers)
powershell -NoProfile -Command "$l = Get-Content 'kraken.cpp'; $i = [array]::IndexOf($l, '// The decompressor will write outside of the target buffer.'); if ($i -lt 1) { exit 1 }; $l[0..($i-1)] | Set-Content -Encoding ascii 'kraken_dec.cpp'"
if errorlevel 1 goto :buildfail
g++ -O2 -fpermissive -w -msse4.1 -o "%EXE%" "%HERE%s2unpack.cpp" kraken_dec.cpp bitknit.cpp lzna.cpp
if errorlevel 1 goto :buildfail
popd
goto :run

rem ---------- 3. unpack ----------
:run
if not exist "%OUT%" mkdir "%OUT%"
echo.
echo Unpacking to "%OUT%"
"%EXE%" "%SAVES%\AnalyticsData.sav" "%OUT%\AnalyticsData.bin"
"%EXE%" "%SAVES%\CampaignsSave.sav" "%OUT%\CampaignsSave.bin"
set /a N=0
for /f "delims=" %%F in ('dir /b /a-d /o-d "%SAVES%\Data\*.sav"') do (
  if !N! lss !COUNT! (
    "!EXE!" "!SAVES!\Data\%%F" "!OUT!\%%~nF.bin"
    set /a N+=1
  )
)
rem list of saves with their dates, to match GUIDs with in-game slots
dir /a-d /o-d "%SAVES%\Data\*.sav" > "%OUT%\saves-list.txt"
echo.
echo Done: %N% saves from Data. Files are in "%OUT%"
explorer "%OUT%"
goto :end

rem ---------- helpers and errors ----------
:findsrc
set "SRC="
for /d %%D in ("%WORK%\ooz-*") do if exist "%%D\kraken.cpp" set "SRC=%%D"
exit /b 0

:nosaves
echo Saves not found: "%SAVES%\CampaignsSave.sav"
goto :fail
:nocpp
echo s2unpack.cpp must be next to this .bat: "%HERE%"
goto :fail
:nocompiler
echo No C++ compiler found. Install "Visual Studio Build Tools" with "Desktop development with C++", or put g++ (MinGW) in PATH.
goto :fail
:buildfail
popd
echo Build failed.
goto :fail
:fail
echo.
echo Something went wrong, see the messages above.
:end
pause
endlocal

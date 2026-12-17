@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 65001 >nul 2>&1

REM ============================================================================
REM Rime Cross-Platform Sync & Deploy Script for Windows (Weasel / 小狼毫)
REM Usage (CMD / PowerShell):
REM   .\build window             Sync & deploy to Windows Weasel
REM   .\build windows            Same as above
REM   .\build                    Auto-detect Windows & deploy
REM   .\build window --dry-run   Preview files without writing
REM ============================================================================

set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"

set "TARGET="
set "DRY_RUN=0"

:parse_args
if "%~1"=="" goto :args_done
if /I "%~1"=="-h" goto :usage
if /I "%~1"=="--help" goto :usage
if /I "%~1"=="--dry-run" (
    set "DRY_RUN=1"
    shift
    goto :parse_args
)
if /I "%~1"=="-n" (
    set "DRY_RUN=1"
    shift
    goto :parse_args
)
if /I "%~1"=="window" (
    set "TARGET=windows"
    shift
    goto :parse_args
)
if /I "%~1"=="windows" (
    set "TARGET=windows"
    shift
    goto :parse_args
)
if /I "%~1"=="win" (
    set "TARGET=windows"
    shift
    goto :parse_args
)
if /I "%~1"=="weasel" (
    set "TARGET=windows"
    shift
    goto :parse_args
)
if /I "%~1"=="macos" (
    set "TARGET=macos"
    shift
    goto :parse_args
)
if /I "%~1"=="mac" (
    set "TARGET=macos"
    shift
    goto :parse_args
)
echo [错误] 未知参数：%~1
goto :usage_err

:args_done
if "%TARGET%"=="" set "TARGET=windows"

if /I "%TARGET%"=="macos" (
    echo [提示] 当前处于 Windows 系统，无法直接部署到 macOS 鼠须管。
    echo 请在 macOS 终端中运行：./build macos
    exit /b 1
)

REM ----------------------------------------------------------------------------
REM 1. 检查本机是否安装了小狼毫 (Weasel)
REM ----------------------------------------------------------------------------
set "WEASEL_ROOT="
set "RIME_USER_DIR="

for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Rime\Weasel" /v WeaselRoot 2^>nul ^| findstr /I "WeaselRoot"') do set "WEASEL_ROOT=%%B"
if not defined WEASEL_ROOT (
    for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\WOW6432Node\Rime\Weasel" /v WeaselRoot 2^>nul ^| findstr /I "WeaselRoot"') do set "WEASEL_ROOT=%%B"
)
if not defined WEASEL_ROOT (
    for /f "tokens=2,*" %%A in ('reg query "HKCU\SOFTWARE\Rime\Weasel" /v WeaselRoot 2^>nul ^| findstr /I "WeaselRoot"') do set "WEASEL_ROOT=%%B"
)

REM 若注册表未命中，扫描常见安装目录
if not defined WEASEL_ROOT (
    for /d %%D in ("%ProgramFiles(x86)%\Rime\weasel-*") do if exist "%%D\WeaselDeployer.exe" set "WEASEL_ROOT=%%D"
)
if not defined WEASEL_ROOT (
    for /d %%D in ("%ProgramFiles%\Rime\weasel-*") do if exist "%%D\WeaselDeployer.exe" set "WEASEL_ROOT=%%D"
)
if not defined WEASEL_ROOT (
    for /d %%D in ("%LOCALAPPDATA%\Rime\weasel-*") do if exist "%%D\WeaselDeployer.exe" set "WEASEL_ROOT=%%D"
)

set "WEASEL_DEPLOYER="
if defined WEASEL_ROOT (
    if exist "%WEASEL_ROOT%\WeaselDeployer.exe" set "WEASEL_DEPLOYER=%WEASEL_ROOT%\WeaselDeployer.exe"
)

if not defined WEASEL_DEPLOYER (
    echo [未检测到小狼毫] 未在本机找到 Weasel（小狼毫）安装目录或 WeaselDeployer.exe。
    echo 请先安装小狼毫：https://rime.im  或执行：winget install Rime.Weasel
    exit /b 1
)

REM 读取小狼毫用户目录（优先注册表自定义路径，否则默认 %APPDATA%\Rime）
for /f "tokens=2,*" %%A in ('reg query "HKCU\SOFTWARE\Rime\Weasel" /v RimeUserDir 2^>nul ^| findstr /I "RimeUserDir"') do set "RIME_USER_DIR=%%B"
if not defined RIME_USER_DIR set "RIME_USER_DIR=%APPDATA%\Rime"

echo [检测成功] 已找到小狼毫 Weasel：%WEASEL_ROOT%
echo [源目录]   %SCRIPT_DIR%
echo [目标目录] %RIME_USER_DIR%

set "FILES=default.yaml default.custom.yaml rime_ice.schema.yaml rime_ice.dict.yaml rime_ice.custom.yaml melt_eng.schema.yaml melt_eng.dict.yaml radical_pinyin.schema.yaml radical_pinyin.dict.yaml custom_phrase.txt symbols_v.yaml symbols_caps_v.yaml weasel.custom.yaml"
set "DIRS=cn_dicts en_dicts lua opencc win_osd"

if "%DRY_RUN%"=="1" (
    echo.
    echo [Dry Run] 以下文件与目录将被同步到 %RIME_USER_DIR%（不改动 user.yaml / installation.yaml / *.userdb）：
    for %%F in (%FILES%) do if exist "%SCRIPT_DIR%\%%F" echo   FILE  %%F
    for %%D in (%DIRS%) do if exist "%SCRIPT_DIR%\%%D" echo   DIR   %%D\
    echo [Dry Run] 随后将执行 "%WEASEL_DEPLOYER%" /deploy
    echo [Dry Run] 并启动 Windows 纯文字状态胶囊 %RIME_USER_DIR%\win_osd\RimeStatusOSD.exe（含开机自启快捷方式）
    exit /b 0
)

if not exist "%RIME_USER_DIR%" mkdir "%RIME_USER_DIR%"

REM 同步 win_osd 前先优雅退出已在运行的 RimeStatusOSD.exe，防止文件占用导致覆盖失败
if exist "%RIME_USER_DIR%\win_osd\RimeStatusOSD.exe" (
    "%RIME_USER_DIR%\win_osd\RimeStatusOSD.exe" --exit >nul 2>&1
    timeout /t 1 /nobreak >nul 2>&1
)

set /a COPIED_FILES=0
for %%F in (%FILES%) do (
    if exist "%SCRIPT_DIR%\%%F" (
        copy /Y "%SCRIPT_DIR%\%%F" "%RIME_USER_DIR%\%%F" >nul
        if errorlevel 1 (
            echo [错误] 复制文件失败：%%F
            exit /b 1
        )
        set /a COPIED_FILES+=1
    )
)

set /a COPIED_DIRS=0
for %%D in (%DIRS%) do (
    if exist "%SCRIPT_DIR%\%%D" (
        robocopy "%SCRIPT_DIR%\%%D" "%RIME_USER_DIR%\%%D" /MIR /NFL /NDL /NJH /NJS /NP /XF .DS_Store Thumbs.db >nul
        if errorlevel 8 (
            echo [错误] 同步目录失败：%%D
            exit /b 1
        )
        set /a COPIED_DIRS+=1
    )
)

echo [同步完成] 已同步 !COPIED_FILES! 个配置文件与 !COPIED_DIRS! 个资源目录（已保留本机词频与 user.yaml）。
echo [正在部署] 运行 WeaselDeployer.exe /deploy ...
start "" /wait "%WEASEL_DEPLOYER%" /deploy
if errorlevel 1 (
    echo [警告] 自动部署返回非零退出码，请右键任务栏小狼毫图标手动点一次「重新部署」。
    exit /b 1
)

REM 使用系统内置 .NET csc.exe 从最新源码现场零依赖编译 RimeStatusOSD.exe
set "OSD_DIR=%RIME_USER_DIR%\win_osd"
set "OSD_EXE=%OSD_DIR%\RimeStatusOSD.exe"
set "OSD_SRC=%OSD_DIR%\RimeStatusOSD.cs"
if exist "%OSD_SRC%" (
    set "CSC_EXE=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
    if not exist "!CSC_EXE!" set "CSC_EXE=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
    if exist "!CSC_EXE!" (
        echo [正在编译] 生成轻量状态胶囊 RimeStatusOSD.exe ...
        set "WPF_DIR=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\WPF"
        if not exist "!WPF_DIR!\UIAutomationClient.dll" set "WPF_DIR=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\WPF"
        "!CSC_EXE!" /nologo /target:winexe /optimize+ /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:Accessibility.dll /r:"!WPF_DIR!\WindowsBase.dll" /r:"!WPF_DIR!\UIAutomationClient.dll" /r:"!WPF_DIR!\UIAutomationTypes.dll" /out:"%OSD_EXE%" "%OSD_SRC%"
        if errorlevel 1 (
            echo [警告] RimeStatusOSD.exe 编译失败，跳过状态胶囊启动。
        )
    )
)

if exist "%OSD_EXE%" (
    echo [启动胶囊] 启动轻量纯文字状态胶囊并写入开机自启 ...
    start "" "%OSD_EXE%" --replace
    powershell -NoProfile -Command "$ws = New-Object -ComObject WScript.Shell; $lnk = $ws.CreateShortcut([Environment]::GetFolderPath('Startup') + '\RimeStatusOSD.lnk'); $lnk.TargetPath = $env:OSD_EXE; $lnk.WorkingDirectory = $env:OSD_DIR; $lnk.Description = 'Rime Weasel Liquid Glass Pure-Text Status Pill'; $lnk.Save()" >nul 2>&1
)

echo [全部完成] Windows 小狼毫配置已同步并生效。
exit /b 0

:usage
echo Rime 配置一键同步与部署脚本（Windows 小狼毫）
echo.
echo 用法：
echo   .\build [window^|windows] [--dry-run]
echo.
echo 示例：
echo   .\build                  自动同步并部署到本机小狼毫
echo   .\build window           检查本机小狼毫，同步配置并重新部署
echo   .\build window --dry-run 仅预览将同步的文件，不写入磁盘
exit /b 0

:usage_err
echo.
call :usage
exit /b 1

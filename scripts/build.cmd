@echo off
setlocal EnableExtensions EnableDelayedExpansion
chcp 65001 >nul 2>&1

REM ============================================================================
REM Rime Cross-Platform Installer & Sync Script for Windows (Weasel / 小狼毫)
REM Usage (Double-click START-WINDOWS.cmd / CMD / PowerShell):
REM   .\START-WINDOWS              Double-click or run interactive menu
REM   .\scripts\build              Interactive menu (auto-detect install status)
REM   .\scripts\build download     Download latest Weasel installer to repo root
REM   .\scripts\build sync         Sync config\ & deploy to local Weasel
REM   .\scripts\build window[s]    Compatible sync command
REM   .\scripts\build sync --dry-run  Preview files without writing
REM ============================================================================

set "SCRIPT_DIR=%~dp0"
if "%SCRIPT_DIR:~-1%"=="\" set "SCRIPT_DIR=%SCRIPT_DIR:~0,-1%"
for %%I in ("%SCRIPT_DIR%\..") do set "ROOT_DIR=%%~fI"
set "CONFIG_DIR=%ROOT_DIR%\config"
cd /d "%ROOT_DIR%"

set "TARGET="
set "ACTION="
set "INTERACTIVE=0"
set "DRY_RUN=0"
set "SKIP_GRAM=0"

set "GRAM_FILE=wanxiang-lts-zh-hans.gram"
set "GRAM_CNB_URL=https://cnb.cool/amzxyz/rime-wanxiang/-/releases/download/model/wanxiang-lts-zh-hans.gram"
set "GRAM_GH_URL=https://github.com/amzxyz/RIME-LMDG/releases/download/LTS/wanxiang-lts-zh-hans.gram"

set "MIRROR_1_NAME=国内加速镜像 1（cdn.gh-proxy.org）"
set "MIRROR_1_PREFIX=https://cdn.gh-proxy.org/"
set "MIRROR_2_NAME=香港加速镜像 2（hk.gh-proxy.org）"
set "MIRROR_2_PREFIX=https://hk.gh-proxy.org/"
set "MIRROR_3_NAME=国内加速镜像 3（gh-proxy.com）"
set "MIRROR_3_PREFIX=https://gh-proxy.com/"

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
if /I "%~1"=="--skip-gram" (
    set "SKIP_GRAM=1"
    shift
    goto :parse_args
)
if /I "%~1"=="menu" (
    set "ACTION=menu"
    shift
    goto :parse_args
)
if /I "%~1"=="download" (
    set "ACTION=download"
    shift
    goto :parse_args
)
if /I "%~1"=="dl" (
    set "ACTION=download"
    shift
    goto :parse_args
)
if /I "%~1"=="install" (
    set "ACTION=download"
    shift
    goto :parse_args
)
if /I "%~1"=="sync" (
    set "ACTION=sync"
    shift
    goto :parse_args
)
if /I "%~1"=="deploy" (
    set "ACTION=sync"
    shift
    goto :parse_args
)
if /I "%~1"=="words" (
    set "ACTION=words"
    shift
    goto :parse_args
)
if /I "%~1"=="window" (
    set "TARGET=windows"
    if not defined ACTION set "ACTION=sync"
    shift
    goto :parse_args
)
if /I "%~1"=="windows" (
    set "TARGET=windows"
    if not defined ACTION set "ACTION=sync"
    shift
    goto :parse_args
)
if /I "%~1"=="win" (
    set "TARGET=windows"
    if not defined ACTION set "ACTION=sync"
    shift
    goto :parse_args
)
if /I "%~1"=="weasel" (
    set "TARGET=windows"
    if not defined ACTION set "ACTION=sync"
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
echo [提示] 无法识别参数：%~1
goto :usage_err

:args_done
if not defined TARGET set "TARGET=windows"

if /I "%TARGET%"=="macos" (
    echo [提示] 当前处于 Windows 系统，无法直接操作 macOS 鼠须管。
    echo 请在 macOS 访达双击 START-MAC.command，或在终端中运行：./scripts/build
    exit /b 1
)

if not defined ACTION (
    if "%DRY_RUN%"=="1" (
        set "ACTION=sync"
    ) else if "%SKIP_GRAM%"=="1" (
        set "ACTION=sync"
    ) else (
        set "ACTION=menu"
        set "INTERACTIVE=1"
    )
) else if /I "%ACTION%"=="menu" (
    set "INTERACTIVE=1"
)

if /I "%ACTION%"=="menu" goto :interactive_menu
if /I "%ACTION%"=="download" (
    call :download_weasel
    exit /b !errorlevel!
)
if /I "%ACTION%"=="sync" (
    call :sync_weasel
    exit /b !errorlevel!
)
if /I "%ACTION%"=="words" (
    call :update_words_weasel
    exit /b !errorlevel!
)
exit /b 0

REM ============================================================================
REM 交互主菜单（支持直接双击 build.cmd 运行，不闪退）
REM ============================================================================
:interactive_menu
call :detect_weasel
call :find_local_installer

set "DEFAULT_CHOICE=1"
if defined WEASEL_DEPLOYER set "DEFAULT_CHOICE=2"

echo.
echo ==================================================
echo           Rime 输入法配置助手（Windows 小狼毫）
echo ==================================================
if defined WEASEL_DEPLOYER (
    echo   当前状态：已安装「小狼毫」输入法
    if defined LOCAL_INSTALLER (
        echo   本地安装包：当前文件夹已有 !LOCAL_INSTALLER!
    ) else (
        echo   本地安装包：当前文件夹暂未保存安装包（如需升级可选 1）
    )
) else (
    echo   当前状态：尚未安装「小狼毫」输入法
    if defined LOCAL_INSTALLER (
        echo   本地安装包：当前文件夹已有 !LOCAL_INSTALLER!（可直接双击安装）
    )
    echo   上手只需 3 步：1.下载安装包 → 2.双击安装 → 3.同步配置
)

echo.
echo   请选择要执行的操作：
echo.
echo   [1] 下载最新安装包
echo       从国内镜像下载最新版小狼毫安装包（.exe）到当前文件夹，
echo       仅保存文件供你双击安装或升级，不会改动系统设置。
echo.
echo   [2] 同步配置并启用
echo       同步词库、皮肤和快捷键并自动刷新生效（保留个人词频），
echo       同时启用轻量状态提示条 RimeStatusOSD.exe（极低内存占用）。
echo   [3] 更新中文词库（联网下载，离线输入）
echo.
echo   [0] 退出
echo --------------------------------------------------

set "MENU_CHOICE="
set /p "MENU_CHOICE=请输入数字 [1/2/3/0] 并按回车（直接回车默认选 %DEFAULT_CHOICE%）："
if not defined MENU_CHOICE set "MENU_CHOICE=%DEFAULT_CHOICE%"
set "MENU_CHOICE=%MENU_CHOICE: =%"

if "%MENU_CHOICE%"=="1" (
    call :download_weasel
    goto :menu_pause
)
if "%MENU_CHOICE%"=="2" (
    call :sync_weasel
    goto :menu_pause
)
if "%MENU_CHOICE%"=="3" (
    call :update_words_weasel
    goto :menu_pause
)
if "%MENU_CHOICE%"=="0" goto :menu_exit
if /I "%MENU_CHOICE%"=="q" goto :menu_exit

echo [提示] 请输入 1、2、3 或 0。
goto :interactive_menu

:menu_pause
echo.
set "NEXT_ACT="
set /p "NEXT_ACT=按回车键返回主菜单（输入 0 直接退出）："
if "%NEXT_ACT%"=="0" goto :menu_exit
if /I "%NEXT_ACT%"=="q" goto :menu_exit
goto :interactive_menu

:menu_exit
echo 已退出，祝打字愉快！
exit /b 0

REM ============================================================================
REM 检测小狼毫安装状态与用户目录
REM ============================================================================
:detect_weasel
set "WEASEL_ROOT="
set "WEASEL_DEPLOYER="
set "RIME_USER_DIR="

for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\Rime\Weasel" /v WeaselRoot 2^>nul ^| findstr /I "WeaselRoot"') do set "WEASEL_ROOT=%%B"
if not defined WEASEL_ROOT (
    for /f "tokens=2,*" %%A in ('reg query "HKLM\SOFTWARE\WOW6432Node\Rime\Weasel" /v WeaselRoot 2^>nul ^| findstr /I "WeaselRoot"') do set "WEASEL_ROOT=%%B"
)
if not defined WEASEL_ROOT (
    for /f "tokens=2,*" %%A in ('reg query "HKCU\SOFTWARE\Rime\Weasel" /v WeaselRoot 2^>nul ^| findstr /I "WeaselRoot"') do set "WEASEL_ROOT=%%B"
)

if not defined WEASEL_ROOT (
    for /d %%D in ("%ProgramFiles(x86)%\Rime\weasel-*") do if exist "%%D\WeaselDeployer.exe" set "WEASEL_ROOT=%%D"
)
if not defined WEASEL_ROOT (
    for /d %%D in ("%ProgramFiles%\Rime\weasel-*") do if exist "%%D\WeaselDeployer.exe" set "WEASEL_ROOT=%%D"
)
if not defined WEASEL_ROOT (
    for /d %%D in ("%LOCALAPPDATA%\Rime\weasel-*") do if exist "%%D\WeaselDeployer.exe" set "WEASEL_ROOT=%%D"
)

if defined WEASEL_ROOT (
    if exist "%WEASEL_ROOT%\WeaselDeployer.exe" set "WEASEL_DEPLOYER=%WEASEL_ROOT%\WeaselDeployer.exe"
)

for /f "tokens=2,*" %%A in ('reg query "HKCU\SOFTWARE\Rime\Weasel" /v RimeUserDir 2^>nul ^| findstr /I "RimeUserDir"') do set "RIME_USER_DIR=%%B"
if not defined RIME_USER_DIR set "RIME_USER_DIR=%APPDATA%\Rime"
exit /b 0

REM ============================================================================
REM 查找主目录已有且完整的小狼毫安装包
REM ============================================================================
:find_local_installer
set "LOCAL_INSTALLER="
for %%F in ("%ROOT_DIR%\weasel-*-installer.exe") do (
    if exist "%%~fF" (
        call :check_valid_exe "%%~fF"
        if !errorlevel! EQU 0 set "LOCAL_INSTALLER=%%~nxF"
    )
)
exit /b 0

REM ============================================================================
REM 校验 .exe 文件大小 (>= 1 MB) 且文件头为 MZ
REM ============================================================================
:check_valid_exe
set "CHK_FILE=%~1"
if not exist "%CHK_FILE%" exit /b 1
set "CHK_SIZE=0"
for %%I in ("%CHK_FILE%") do set "CHK_SIZE=%%~zI"
if !CHK_SIZE! LSS 1048576 exit /b 1
powershell -NoProfile -ExecutionPolicy Bypass -Command "$p=$env:CHK_FILE; $fs=[IO.File]::OpenRead($p); try { $b=New-Object byte[] 2; $n=$fs.Read($b,0,2); if($n -eq 2 -and $b[0] -eq 77 -and $b[1] -eq 90){exit 0} else {exit 1} } finally { $fs.Dispose() }" >nul 2>&1
exit /b %errorlevel%

REM ============================================================================
REM 解析最新小狼毫安装包地址（GitHub API -> rime.im 官网 -> 国内镜像回退）
REM ============================================================================
:resolve_weasel_latest
set "RESOLVED_VER="
set "RESOLVED_FILE="
set "RESOLVED_GH_URL="
set "RESOLVED_SOURCE="

set "PS_RESOLVE=[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; "
set "PS_RESOLVE=!PS_RESOLVE!$ver=''; $file=''; $url=''; $src=''; "
set "PS_RESOLVE=!PS_RESOLVE!try { $r=Invoke-RestMethod -Uri 'https://api.github.com/repos/rime/weasel/releases/latest' -Headers @{'User-Agent'='rime-sync-helper'} -TimeoutSec 10; $a=$r.assets | Where-Object { $_.name -match '^weasel-.*-installer\.exe$' } | Select-Object -First 1; if($a){ $ver=$r.tag_name; $file=$a.name; $url=$a.browser_download_url; $src='GitHub 官方发布接口（api.github.com）' } } catch {}; "
set "PS_RESOLVE=!PS_RESOLVE!if(-not $url){ try { $h=(Invoke-WebRequest -UseBasicParsing -Uri 'https://rime.im/download/' -Headers @{'User-Agent'='Mozilla/5.0'} -TimeoutSec 12).Content; $ms=[regex]::Matches($h,'https://github\.com/rime/weasel/releases/download/([^\x22\x3c\x3e\s]+)/(weasel-[^\x22\x3c\x3e\s]+-installer\.exe)'); $best=$ms | Sort-Object { try { [version]($_.Groups[1].Value -replace '[^0-9.]','') } catch { [version]'0.0' } } | Select-Object -Last 1; if($best){ $ver=$best.Groups[1].Value; $file=$best.Groups[2].Value; $url=$best.Value; $src='Rime 官网下载页（rime.im）' } } catch {} }; "
set "PS_RESOLVE=!PS_RESOLVE!if(-not $url){ foreach($px in @('https://cdn.gh-proxy.org/','https://hk.gh-proxy.org/')){ try { $h=(Invoke-WebRequest -UseBasicParsing -Uri ($px + 'https://github.com/rime/weasel/releases/latest') -Headers @{'User-Agent'='Mozilla/5.0'} -TimeoutSec 10).Content; $tm=[regex]::Match($h,'rime/weasel/releases/tag/([0-9A-Za-z._-]+)'); if($tm.Success){ $tag=$tm.Groups[1].Value; $ah=(Invoke-WebRequest -UseBasicParsing -Uri ($px + 'https://github.com/rime/weasel/releases/expanded_assets/' + $tag) -Headers @{'User-Agent'='Mozilla/5.0'} -TimeoutSec 10).Content; $am=[regex]::Match($ah,'/rime/weasel/releases/download/[^\x22\x3c\x3e\s]+/(weasel-[^\x22\x3c\x3e\s]+-installer\.exe)'); if($am.Success){ $ver=$tag; $file=$am.Groups[1].Value; $url='https://github.com' + $am.Value; $src='国内镜像版本查询（' + ($px -replace '^https://|/$','') + '）'; break } } } catch {} } }; "
set "PS_RESOLVE=!PS_RESOLVE!if($url){ [Console]::OutputEncoding=[Text.UTF8Encoding]::new($false); Write-Output ($ver + '|' + $file + '|' + $url + '|' + $src) }"

for /f "usebackq tokens=1-4 delims=|" %%A in (`powershell -NoProfile -ExecutionPolicy Bypass -Command "!PS_RESOLVE!" 2^>nul`) do (
    set "RESOLVED_VER=%%A"
    set "RESOLVED_FILE=%%B"
    set "RESOLVED_GH_URL=%%C"
    set "RESOLVED_SOURCE=%%D"
)

if not defined RESOLVED_GH_URL exit /b 1
exit /b 0

REM ============================================================================
REM 单线路下载封装（优先 curl.exe 断点续传，无 curl 时回退 PowerShell）
REM ============================================================================
:try_download_installer
set "DL_CH_NAME=%~1"
set "DL_CH_URL=%~2"
set "DL_PART=%~3"
set "DL_DEST=%~4"

REM 若残留 .part 文件头不是有效 MZ，先删除防止断点续传污染
if exist "!DL_PART!" (
    powershell -NoProfile -ExecutionPolicy Bypass -Command "$p=$env:DL_PART; $fs=[IO.File]::OpenRead($p); try { $b=New-Object byte[] 2; $n=$fs.Read($b,0,2); if($n -eq 2 -and $b[0] -eq 77 -and $b[1] -eq 90){exit 0} else {exit 1} } finally { $fs.Dispose() }" >nul 2>&1
    if errorlevel 1 del /F /Q "!DL_PART!" >nul 2>&1
)

echo       下载渠道：!DL_CH_NAME!
echo       下载地址：!DL_CH_URL!

where curl.exe >nul 2>&1
if not errorlevel 1 (
    curl.exe -fL --progress-bar --connect-timeout 12 --max-time 300 -C - -o "!DL_PART!" "!DL_CH_URL!"
    set "DL_RC=!errorlevel!"
    if "!DL_RC!"=="0" (
        call :check_valid_exe "!DL_PART!"
        if !errorlevel! EQU 0 (
            move /Y "!DL_PART!" "!DL_DEST!" >nul
            set "USED_CHANNEL=!DL_CH_NAME!"
            exit /b 0
        )
        del /F /Q "!DL_PART!" >nul 2>&1
    ) else if "!DL_RC!"=="33" (
        del /F /Q "!DL_PART!" >nul 2>&1
    )
    exit /b 1
)

powershell -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12; Invoke-WebRequest -UseBasicParsing -Uri $env:DL_CH_URL -OutFile $env:DL_PART -TimeoutSec 300" >nul 2>&1
if not errorlevel 1 (
    call :check_valid_exe "!DL_PART!"
    if !errorlevel! EQU 0 (
        move /Y "!DL_PART!" "!DL_DEST!" >nul
        set "USED_CHANNEL=!DL_CH_NAME!"
        exit /b 0
    )
)
del /F /Q "!DL_PART!" >nul 2>&1
exit /b 1

REM ============================================================================
REM [1] 下载最新小狼毫安装包到主目录
REM ============================================================================
:download_weasel
echo.
echo [1/2] 正在查询最新版 小狼毫（Weasel）信息...
call :resolve_weasel_latest
if errorlevel 1 (
    echo [提示] 暂时无法获取最新版本信息，可能是当前网络不稳定。
    echo.
    echo 你可以选择下面任意一种方式：
    echo   方式 1：稍后重新选 [1] 再试一次。
    echo   方式 2：直接用浏览器访问 https://rime.im 手动下载安装，装好后回来选 [2] 同步配置。
    exit /b 1
)

echo       信息来源：%RESOLVED_SOURCE%
echo       最新版本：%RESOLVED_VER%
echo       文件名称：%RESOLVED_FILE%

set "DEST_PATH=%ROOT_DIR%\%RESOLVED_FILE%"
set "PART_PATH=%DEST_PATH%.part"
set "USED_CHANNEL="

if "%DRY_RUN%"=="1" (
    echo.
    echo [预览模式] 将按以下顺序尝试下载 %RESOLVED_FILE% 到主目录：
    if defined GITHUB_PROXY (
        set "UPX=%GITHUB_PROXY%"
        if not "!UPX:~-1!"=="/" set "UPX=!UPX!/"
        echo   - 自定义加速源：!UPX!%RESOLVED_GH_URL%
    )
    echo   - %MIRROR_1_NAME%：%MIRROR_1_PREFIX%%RESOLVED_GH_URL%
    echo   - %MIRROR_2_NAME%：%MIRROR_2_PREFIX%%RESOLVED_GH_URL%
    echo   - %MIRROR_3_NAME%：%MIRROR_3_PREFIX%%RESOLVED_GH_URL%
    echo   - GitHub 官方源（github.com）：%RESOLVED_GH_URL%
    exit /b 0
)

call :check_valid_exe "%DEST_PATH%"
if not errorlevel 1 (
    echo.
    echo [提示] 当前文件夹已经存在最新版 %RESOLVED_FILE%（已校验完整），无需重复下载。
    set "USED_CHANNEL=本地已缓存"
    goto :download_weasel_done
)

if exist "%DEST_PATH%" del /F /Q "%DEST_PATH%" >nul 2>&1
echo.
echo [2/2] 正在下载安装包到当前文件夹（支持断点续传，请勿关闭窗口）...

if defined GITHUB_PROXY (
    set "UPX=%GITHUB_PROXY%"
    if not "!UPX:~-1!"=="/" set "UPX=!UPX!/"
    call :try_download_installer "自定义加速源（GITHUB_PROXY）" "!UPX!%RESOLVED_GH_URL%" "%PART_PATH%" "%DEST_PATH%"
    if not errorlevel 1 goto :download_weasel_done
    echo       [提示] 自定义加速源连接失败，自动切换国内加速镜像...
)

call :try_download_installer "%MIRROR_1_NAME%" "%MIRROR_1_PREFIX%%RESOLVED_GH_URL%" "%PART_PATH%" "%DEST_PATH%"
if not errorlevel 1 goto :download_weasel_done
echo       [提示] %MIRROR_1_NAME% 响应较慢或校验未通过，自动切换下一线路...

call :try_download_installer "%MIRROR_2_NAME%" "%MIRROR_2_PREFIX%%RESOLVED_GH_URL%" "%PART_PATH%" "%DEST_PATH%"
if not errorlevel 1 goto :download_weasel_done
echo       [提示] %MIRROR_2_NAME% 响应较慢或校验未通过，自动切换下一线路...

call :try_download_installer "%MIRROR_3_NAME%" "%MIRROR_3_PREFIX%%RESOLVED_GH_URL%" "%PART_PATH%" "%DEST_PATH%"
if not errorlevel 1 goto :download_weasel_done
echo       [提示] %MIRROR_3_NAME% 响应较慢或校验未通过，自动切换官方源...

call :try_download_installer "GitHub 官方源（github.com）" "%RESOLVED_GH_URL%" "%PART_PATH%" "%DEST_PATH%"
if not errorlevel 1 goto :download_weasel_done

echo.
echo [提示] 尝试了国内加速镜像与官方源均未能下载成功，可能是当前网络受限或波动。
echo.
echo 你可以选择下面任意一种方式：
echo   方式 1：稍后重新选 [1] 再试（已下载的部分会自动续传，不会白下）。
echo   方式 2：直接用浏览器访问 https://rime.im 手动下载安装，
echo           装好后回来选 [2] 同步配置即可。
echo   （进阶用户：可先设置环境变量 GITHUB_PROXY 指定自定义加速前缀后重试）
exit /b 1

:download_weasel_done
echo.
echo ==================================================
echo   下载完成！安装包已保存在当前文件夹：
echo   文件名称：%RESOLVED_FILE%
echo   下载来源：%USED_CHANNEL%
echo ==================================================
echo   接下来请按下面 3 步操作：
echo.
echo   第 1 步：双击当前文件夹里的 %RESOLVED_FILE%，
echo            一路点「安装 / 下一步」完成安装。
echo   第 2 步：安装完成后，桌面右下角任务栏出现「小狼毫」图标即表示装好。
echo   第 3 步：回到主目录再次双击 START-WINDOWS.cmd，选择 [2] 同步配置并启用。
echo.

if "%INTERACTIVE%"=="1" (
    set "OPEN_ANS="
    set /p "OPEN_ANS=是否立即为你打开安装包？[y/N]："
    if /I "!OPEN_ANS!"=="y" (
        echo 正在打开 %RESOLVED_FILE%，请按弹出的安装向导完成安装...
        start "" "%DEST_PATH%"
    ) else if /I "!OPEN_ANS!"=="yes" (
        echo 正在打开 %RESOLVED_FILE%，请按弹出的安装向导完成安装...
        start "" "%DEST_PATH%"
    ) else (
        echo 好的，安装包已留在当前文件夹，你可以随时双击安装。
    )
)
exit /b 0

REM ============================================================================
REM 单线路下载智能长句词库封装
REM ============================================================================
:try_download_gram
set "G_NAME=%~1"
set "G_URL=%~2"
set "G_PART=%~3"
set "G_DEST=%~4"

echo       下载渠道：!G_NAME!
echo       下载地址：!G_URL!
curl.exe -fL --progress-bar --connect-timeout 15 --max-time 600 -C - -o "!G_PART!" "!G_URL!"
set "CURL_RC=!errorlevel!"
if "!CURL_RC!"=="0" (
    set "PART_SIZE=0"
    if exist "!G_PART!" for %%I in ("!G_PART!") do set "PART_SIZE=%%~zI"
    if !PART_SIZE! GEQ 100000000 (
        move /Y "!G_PART!" "!G_DEST!" >nul
        set "SRC_GRAM_SIZE=!PART_SIZE!"
        set "GRAM_DL_OK=1"
        echo       下载完成（来源：!G_NAME!）。
        exit /b 0
    ) else (
        del /F /Q "!G_PART!" >nul 2>&1
    )
) else if "!CURL_RC!"=="33" (
    del /F /Q "!G_PART!" >nul 2>&1
)
exit /b 1

REM ============================================================================
REM [2] 同步 config\ 配置并部署小狼毫（含 RimeStatusOSD.exe）
REM ============================================================================
:sync_weasel
if not exist "%CONFIG_DIR%" (
    echo [提示] 未找到配置目录：%CONFIG_DIR%，请确认目录完整后再运行。
    exit /b 1
)

call :detect_weasel

if not defined WEASEL_DEPLOYER (
    echo.
    echo [提示] 还没在你的电脑上检测到「小狼毫」输入法，暂时无法同步配置。
    echo        需要先安装输入法本体，再回来把配置同步进去。
    if "%INTERACTIVE%"=="1" (
        echo.
        set "DL_ANS="
        set /p "DL_ANS=是否现在帮你从国内镜像下载最新安装包？[Y/n]："
        if /I "!DL_ANS!"=="n" (
            echo 好的，稍后你可以随时回来选 [1] 下载安装包。
            exit /b 0
        )
        if /I "!DL_ANS!"=="no" (
            echo 好的，稍后你可以随时回来选 [1] 下载安装包。
            exit /b 0
        )
        call :download_weasel
        exit /b !errorlevel!
    ) else (
        echo        你可以运行：.\scripts\build download 从国内镜像下载最新安装包，或访问 https://rime.im 手动安装。
        exit /b 1
    )
)

set "FILES=default.yaml default.custom.yaml rime_ice.schema.yaml rime_ice.dict.yaml rime_ice.custom.yaml melt_eng.schema.yaml melt_eng.dict.yaml radical_pinyin.schema.yaml radical_pinyin.dict.yaml custom_phrase.txt symbols_v.yaml symbols_caps_v.yaml weasel.custom.yaml"
set "DIRS=cn_dicts en_dicts lua opencc win_osd"

if "%DRY_RUN%"=="1" (
    echo.
    echo [预览模式] 检测到小狼毫 Weasel：%WEASEL_ROOT%
    echo [预览模式] 配置来源：%CONFIG_DIR%
    echo [预览模式] 同步目标：%RIME_USER_DIR%
    echo [预览模式] 以下文件与文件夹将被同步（保留你的个人词频与本机设置）：
    for %%F in (%FILES%) do if exist "%CONFIG_DIR%\%%F" echo   FILE  %%F
    for %%D in (%DIRS%) do if exist "%CONFIG_DIR%\%%D" echo   DIR   %%D\
    if "%SKIP_GRAM%"=="1" (
        echo   SKIP  %GRAM_FILE%（已指定 --skip-gram）
    ) else if exist "%CONFIG_DIR%\%GRAM_FILE%" (
        echo   GRAM  %GRAM_FILE%（使用 config\ 本地缓存，免下载）
    ) else if exist "%RIME_USER_DIR%\%GRAM_FILE%" (
        echo   GRAM  %GRAM_FILE%（目标目录已存在，直接复用）
    ) else (
        echo   GRAM  %GRAM_FILE%（将优先从 CNB 国内官方镜像下载约 366 MB，失败自动回退国内加速/GitHub）
    )
    echo [预览模式] 随后将自动刷新小狼毫配置，并编译启动状态提示条 RimeStatusOSD.exe。
    exit /b 0
)

echo.
echo 开始同步配置，整个过程只需几秒到几十秒（不会影响你的个人打字词频）：
echo.
echo [1/3] 正在复制词库、皮肤和快捷键配置...

if not exist "%RIME_USER_DIR%" mkdir "%RIME_USER_DIR%"

set "WORD_PACK=rime_ice_local_words.dict.yaml"
set "WORD_PACK_LOCK=%RIME_USER_DIR%\!WORD_PACK!.lock"
mkdir "!WORD_PACK_LOCK!" 2>nul
if errorlevel 1 (
    echo [提示] 中文词库正在同步或更新，请稍后再试。
    exit /b 1
)
call :sync_weasel_locked
set "SYNC_STATUS=!errorlevel!"
rmdir "!WORD_PACK_LOCK!"
exit /b !SYNC_STATUS!

:sync_weasel_locked
REM 仅在首次部署放入词库种子，保留独立更新下载的版本。
if not exist "%RIME_USER_DIR%\!WORD_PACK!" (
    copy /-Y "%CONFIG_DIR%\word-pack\!WORD_PACK!" "%RIME_USER_DIR%\!WORD_PACK!" <nul >nul
    if not exist "%RIME_USER_DIR%\!WORD_PACK!" (
        echo [提示] 初始中文词库复制失败。
        exit /b 1
    )
)

REM 同步 win_osd 前先优雅退出已在运行的 RimeStatusOSD.exe，防止文件占用导致覆盖失败
if exist "%RIME_USER_DIR%\win_osd\RimeStatusOSD.exe" (
    "%RIME_USER_DIR%\win_osd\RimeStatusOSD.exe" --exit >nul 2>&1
    timeout /t 1 /nobreak >nul 2>&1
)

set /a COPIED_FILES=0
for %%F in (%FILES%) do (
    if exist "%CONFIG_DIR%\%%F" (
        copy /Y "%CONFIG_DIR%\%%F" "%RIME_USER_DIR%\%%F" >nul
        if errorlevel 1 (
            echo [提示] 复制文件失败：%%F，请确认没有程序占用该文件后重试。
            exit /b 1
        )
        set /a COPIED_FILES+=1
    )
)

set /a COPIED_DIRS=0
for %%D in (%DIRS%) do (
    if exist "%CONFIG_DIR%\%%D" (
        robocopy "%CONFIG_DIR%\%%D" "%RIME_USER_DIR%\%%D" /MIR /NFL /NDL /NJH /NJS /NP /XF .DS_Store Thumbs.db >nul
        if errorlevel 8 (
            echo [提示] 同步文件夹失败：%%D，请确认没有程序占用后重试。
            exit /b 1
        )
        set /a COPIED_DIRS+=1
    )
)

echo       完成（已同步 !COPIED_FILES! 个配置文件与 !COPIED_DIRS! 个词库/插件文件夹）。
echo.

REM [2/3] 智能长句联想词库同步（config\wanxiang-lts-zh-hans.gram）
if "%SKIP_GRAM%"=="1" (
    echo [2/3] 已指定跳过智能长句联想词库（%GRAM_FILE%）。
    goto :after_gram
)

echo [2/3] 正在准备智能长句联想词库（%GRAM_FILE%，约 366 MB）...
set "SRC_GRAM=%CONFIG_DIR%\%GRAM_FILE%"
set "DST_GRAM=%RIME_USER_DIR%\%GRAM_FILE%"
set "SRC_GRAM_SIZE=0"
set "DST_GRAM_SIZE=0"
if exist "!SRC_GRAM!" for %%I in ("!SRC_GRAM!") do set "SRC_GRAM_SIZE=%%~zI"
if exist "!DST_GRAM!" for %%I in ("!DST_GRAM!") do set "DST_GRAM_SIZE=%%~zI"

if !SRC_GRAM_SIZE! GEQ 100000000 goto :gram_link_or_copy
if !DST_GRAM_SIZE! GEQ 100000000 (
    echo       已就绪：目标目录已有完整词库，直接复用。
    goto :after_gram
)
where curl.exe >nul 2>&1
if errorlevel 1 (
    echo       [提示] 当前系统未找到 curl.exe，暂跳过自动下载长句词库（不影响日常打字）。
    goto :after_gram
)

echo       本地暂无该词库，正在自动下载（支持断点续传，请稍候）...
set "GRAM_DL_OK=0"
set "CNB_PART=!SRC_GRAM!.cnb.part"
set "GH_PART=!SRC_GRAM!.gh.part"

call :try_download_gram "CNB 国内官方镜像（cnb.cool）" "%GRAM_CNB_URL%" "!CNB_PART!" "!SRC_GRAM!"
if "!GRAM_DL_OK!"=="1" goto :gram_clean_parts

if defined GITHUB_PROXY (
    set "G_UPX=%GITHUB_PROXY%"
    if not "!G_UPX:~-1!"=="/" set "G_UPX=!G_UPX!/"
    echo       [提示] CNB 镜像未成功，自动切换自定义加速源...
    call :try_download_gram "自定义加速源（GITHUB_PROXY）" "!G_UPX!%GRAM_GH_URL%" "!GH_PART!" "!SRC_GRAM!"
    if "!GRAM_DL_OK!"=="1" goto :gram_clean_parts
)

echo       [提示] 自动切换国内加速镜像...
call :try_download_gram "%MIRROR_1_NAME%" "%MIRROR_1_PREFIX%%GRAM_GH_URL%" "!GH_PART!" "!SRC_GRAM!"
if "!GRAM_DL_OK!"=="1" goto :gram_clean_parts

echo       [提示] %MIRROR_1_NAME% 较慢，自动切换下一线路...
call :try_download_gram "%MIRROR_2_NAME%" "%MIRROR_2_PREFIX%%GRAM_GH_URL%" "!GH_PART!" "!SRC_GRAM!"
if "!GRAM_DL_OK!"=="1" goto :gram_clean_parts

echo       [提示] 自动切换 GitHub 官方源...
call :try_download_gram "GitHub 官方源（github.com）" "%GRAM_GH_URL%" "!GH_PART!" "!SRC_GRAM!"
if "!GRAM_DL_OK!"=="1" goto :gram_clean_parts

echo       [提示] 网络较慢暂未下完智能长句词库，不影响日常打字，下次再选一次 [2] 会自动续传补全。
goto :after_gram

:gram_clean_parts
del /F /Q "!CNB_PART!" "!GH_PART!" "!SRC_GRAM!.part" >nul 2>&1

:gram_link_or_copy
if !SRC_GRAM_SIZE! GEQ 100000000 (
    if /I "!SRC_GRAM!"=="!DST_GRAM!" (
        echo       已就绪：词库已在输入法目录。
    ) else if !DST_GRAM_SIZE! EQU !SRC_GRAM_SIZE! (
        echo       已就绪：直接使用本地文件（不占双倍磁盘空间）。
    ) else (
        if exist "!DST_GRAM!" del /F /Q "!DST_GRAM!" >nul 2>&1
        mklink /H "!DST_GRAM!" "!SRC_GRAM!" >nul 2>&1
        if not errorlevel 1 (
            echo       已就绪：已关联到输入法目录（不占双倍磁盘空间）。
        ) else (
            copy /Y "!SRC_GRAM!" "!DST_GRAM!" >nul
            if not errorlevel 1 (
                echo       已就绪：已复制到输入法目录。
            ) else (
                echo       [提示] 长句词库当前可能正被小狼毫占用，将继续应用其余配置。
            )
        )
    )
)

:after_gram
echo.
echo [3/3] 正在应用配置并刷新输入法使其生效...
start "" /wait "%WEASEL_DEPLOYER%" /deploy
if errorlevel 1 (
    echo [提示] 自动刷新未完全成功，请右键桌面右下角小狼毫图标手动点一次「重新部署」。
    exit /b 1
)

REM 使用系统内置 .NET csc.exe 从源码零依赖编译轻量状态提示条 RimeStatusOSD.exe
set "OSD_DIR=%RIME_USER_DIR%\win_osd"
set "OSD_EXE=%OSD_DIR%\RimeStatusOSD.exe"
set "OSD_SRC=%OSD_DIR%\RimeStatusOSD.cs"
if exist "%OSD_SRC%" (
    set "CSC_EXE=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
    if not exist "!CSC_EXE!" set "CSC_EXE=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\csc.exe"
    if exist "!CSC_EXE!" (
        echo       正在生成并启动轻量状态提示条 RimeStatusOSD.exe（已设开机自启）...
        set "WPF_DIR=%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\WPF"
        if not exist "!WPF_DIR!\UIAutomationClient.dll" set "WPF_DIR=%WINDIR%\Microsoft.NET\Framework\v4.0.30319\WPF"
        "!CSC_EXE!" /nologo /target:winexe /optimize+ /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll /r:Accessibility.dll /r:"!WPF_DIR!\WindowsBase.dll" /r:"!WPF_DIR!\UIAutomationClient.dll" /r:"!WPF_DIR!\UIAutomationTypes.dll" /out:"%OSD_EXE%" "%OSD_SRC%" >nul 2>&1
        if errorlevel 1 (
            echo       [提示] RimeStatusOSD.exe 生成失败，已跳过（不影响正常打字）。
        )
    )
)

if exist "%OSD_EXE%" (
    start "" "%OSD_EXE%" --replace
    powershell -NoProfile -Command "$ws = New-Object -ComObject WScript.Shell; $lnk = $ws.CreateShortcut([Environment]::GetFolderPath('Startup') + '\RimeStatusOSD.lnk'); $lnk.TargetPath = $env:OSD_EXE; $lnk.WorkingDirectory = $env:OSD_DIR; $lnk.Description = 'Rime Weasel Liquid Glass Pure-Text Status Pill'; $lnk.Save()" >nul 2>&1
)

echo.
echo ==================================================
echo   全部完成！小狼毫配置已生效，现在可以直接打字了。
echo ==================================================
echo   常用快捷键备忘：
echo     · 切换中 / 英文 ：按一下 Shift
echo     · 切换简 / 繁体 ：按 Control + ,
echo     · 德语特殊字符  ：Control + ' / ; / [ / - 输出 ä / ö / ü / ß（加 Shift 大写）
echo.
echo   关于后台小工具 RimeStatusOSD.exe：
echo     · 它是做什么的：用来替代小狼毫自带带大图标的旧提示框，在你切换
echo                     中/英/繁/德文时，在光标附近显示干净的纯文字小标签。
echo     · 资源占用极低：纯本地离线运行、不联网无弹窗，内存占用极低（约数 MB），
echo                     几乎不消耗电脑性能，已自动设为开机启动。
echo     · 关闭它会怎样：如果你在任务管理器结束它，或从开机启动里删掉它，
echo                     完全不影响正常打字和任何快捷键！只是切换语言时屏幕上
echo                     不再弹出状态小标签；以后想恢复，重新选一次 [2] 即可。
echo.
echo   小提示：若刚装完未立即生效，右键桌面右下角小狼毫图标点一次「重新部署」。
exit /b 0

:update_words_weasel
call :detect_weasel
if not defined WEASEL_DEPLOYER (
    echo [提示] 请先安装小狼毫并同步配置。
    exit /b 1
)
if "%DRY_RUN%"=="1" (
    echo [预览模式] 将更新 "%RIME_USER_DIR%" 中的独立中文词库。
    exit /b 0
)
where node >nul 2>&1
if errorlevel 1 (
    echo [提示] 联网更新需要 Node.js 20 或更新版本。
    exit /b 1
)
node "%SCRIPT_DIR%\update-words.mjs" "%RIME_USER_DIR%" "%WEASEL_DEPLOYER%" /deploy
set "WORD_UPDATE_STATUS=!errorlevel!"
if "!WORD_UPDATE_STATUS!"=="10" exit /b 0
exit /b !WORD_UPDATE_STATUS!

:usage
echo Rime 输入法配置助手（Windows 小狼毫）
echo.
echo 用法：
echo   .\START-WINDOWS                   双击或运行进入交互菜单（推荐）
echo   .\scripts\build                   进入交互菜单（支持直接双击 START-WINDOWS.cmd）
echo   .\scripts\build download          自动从国内镜像下载最新小狼毫安装包到主目录
echo   .\scripts\build sync [--dry-run]  同步 config\ 配置并刷新小狼毫使其生效
echo   .\scripts\build words            联网更新独立中文词库（需要 Node.js 20+）
echo   .\scripts\build [window^|windows]  兼容旧版命令，直接同步并部署小狼毫
echo.
echo 可选参数：
echo   --dry-run, -n                     仅预览将同步的文件，不写入磁盘
echo   --skip-gram                       跳过智能长句词库（约 366 MB）下载与同步
echo   -h, --help                        显示本帮助信息
echo.
echo 环境变量（进阶）：
echo   set GITHUB_PROXY=https://cdn.gh-proxy.org/   自定义 GitHub 下载加速前缀
exit /b 0

:usage_err
echo.
call :usage
exit /b 1

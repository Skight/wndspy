@echo off
REM ============================================================
REM  WndSpy 构建脚本（MSVC Build Tools / VS 2022）
REM
REM  用法：build.bat [Debug|Release] [Win32|x64]
REM  默认：Release Win32
REM
REM  注意构建顺序：WndSpy.dll 必须先于 WndSpy.exe 产出，
REM  因为 WndSpy.RC 把 DLL 作为 RCDATA 资源嵌入 exe。
REM ============================================================

setlocal enabledelayedexpansion

set "CFG=%~1"
set "PLAT=%~2"
if "%CFG%"=="" set "CFG=Release"
if "%PLAT%"=="" set "PLAT=Win32"

set "ROOT=%~dp0"
set "SLN=%ROOT%WndSpy.sln"

echo ============================================================
echo  WndSpy build
echo  Configuration : %CFG%^|%PLAT%
echo  Solution      : %SLN%
echo ============================================================
echo.

REM ---------- 定位 MSBuild ----------
set "MSBUILD="

if exist "%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" (
    for /f "usebackq tokens=*" %%i in (`"%ProgramFiles(x86)%\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -requires Microsoft.Component.MSBuild -find MSBuild\**\Bin\MSBuild.exe`) do (
        set "MSBUILD=%%i"
    )
)

if "%MSBUILD%"=="" (
    if exist "%ProgramFiles%\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\MSBuild.exe" (
        set "MSBUILD=%ProgramFiles%\Microsoft Visual Studio\2022\BuildTools\MSBuild\Current\Bin\MSBuild.exe"
    )
)

if "%MSBUILD%"=="" (
    echo [ERROR] 未找到 MSBuild.exe。
    echo.
    echo 请确认已安装 Visual Studio Build Tools 2022，并勾选
    echo "使用 C++ 的桌面开发" 工作负载。
    echo.
    echo 安装命令（需管理员权限）：
    echo   winget install Microsoft.VisualStudio.2022.BuildTools --override "--quiet --wait --norestart --add Microsoft.VisualStudio.Workload.VCTools --add Microsoft.VisualStudio.Component.VC.ATLMFC --includeRecommended"
    echo.
    exit /b 1
)

echo [INFO] MSBuild: %MSBUILD%
echo.

REM ---------- 构建 ----------
REM 解决方案中已声明 WndSpy 依赖 WndSpyLib，MSBuild 会按正确顺序构建。
"%MSBUILD%" "%SLN%" /nologo /p:Configuration=%CFG% /p:Platform=%PLAT% /m /v:minimal

if errorlevel 1 (
    echo.
    echo [FAILED] 构建失败，请查看上方错误输出。
    exit /b 1
)
echo.
echo ============================================================
echo  [OK] 构建成功
echo.
echo  输出目录：
echo    exe : %ROOT%bin\%CFG%\%PLAT%\WndSpy.exe
echo    dll : %ROOT%Source\WndSpyLib\%CFG%\WndSpy.dll
echo.
echo  首次运行建议以管理员身份启动，
echo  WndSpy 需要 SeDebugPrivilege 才能跨进程读取窗口信息。
echo.
if /i "%PLAT%"=="x64" (
    echo  [注意] x64 版本只能检查 64 位窗口。
    echo  hook DLL 需注入目标进程，位数必须与目标一致；
    echo  如需检查 32 位程序，请另行构建 Win32 版本。
    echo.
)
echo ============================================================
exit /b 0

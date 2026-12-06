@echo off
REM ============================================================
REM  WndSpy 提交推送工具
REM  用法：sync.bat "提交说明"
REM  流程：暂存全部改动 -> 提交 -> 推送到 GitHub(Skight/wndspy)
REM ============================================================
setlocal

if "%~1"=="" (
    echo [ERROR] 请提供提交说明。
    echo 用法: sync.bat "提交说明"
    exit /b 1
)

cd /d "%~dp0"

echo [1/3] 暂存改动...
git add -A
if errorlevel 1 exit /b 1

echo [2/3] 提交...
git commit -m "%~1"
if errorlevel 1 (
    echo [提示] 没有可提交的改动或提交失败。
    exit /b 1
)

echo [3/3] 推送到 GitHub...
git push origin master
if errorlevel 1 (
    echo.
    echo [ERROR] 推送失败。常见原因：
    echo   1. 公钥还没贴到 GitHub: https://github.com/settings/ssh/new
    echo   2. 网络不通: 测试命令 git ls-remote origin
    exit /b 1
)

echo.
echo [OK] 已同步到 https://github.com/Skight/wndspy
endlocal

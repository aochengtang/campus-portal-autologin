@echo off
chcp 65001 >nul
echo ============================================
echo   Campus Portal AutoLogin - Windows 一键安装
echo ============================================
echo.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install_task.ps1"
echo.
if %errorlevel%==0 (
    echo [成功] 已开启开机自动登录！请勿移动或删除本文件夹。
    echo 如需立即测试，可双击运行 2_Test_Now.bat
) else (
    echo [失败] 安装未完成，请检查上方报错信息。
)
echo.
pause

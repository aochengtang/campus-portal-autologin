@echo off
chcp 65001 >nul
echo 正在卸载校园网开机自动登录任务...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install_task.ps1" -Uninstall
echo.
pause

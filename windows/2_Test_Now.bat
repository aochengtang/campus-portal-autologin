@echo off
chcp 65001 >nul
echo 正在强制测试打开校园网认证页...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0auto_login.ps1" -ForceOpen
echo 已执行完成（若未弹出浏览器，请确认已连接校园网 Wi-Fi）。
pause

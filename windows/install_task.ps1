param(
    [switch]$Uninstall
)

$TaskName = 'CampusPortalAutoLogin'

if ($Uninstall) {
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Write-Output "已卸载任务计划: $TaskName"
    exit 0
}

$ScriptPath = Join-Path $PSScriptRoot 'auto_login.ps1'
if (-not (Test-Path $ScriptPath)) {
    throw "未找到脚本: $ScriptPath"
}

$action = New-ScheduledTaskAction `
    -Execute 'powershell.exe' `
    -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$ScriptPath`""
$trigger = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
$trigger.Delay = 'PT3S'
$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 2)

Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $action `
    -Trigger $trigger `
    -Settings $settings `
    -Description '开机登录后自动检测校园网并拉起浏览器完成认证' `
    -Force | Select-Object TaskName, State

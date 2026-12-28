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

function New-EventTrigger([string]$Subscription, [string]$Delay = 'PT3S') {
    $cimClass = Get-CimClass -ClassName MSFT_TaskEventTrigger -Namespace Root/Microsoft/Windows/TaskScheduler
    $t = New-CimInstance -CimClass $cimClass -ClientOnly
    $t.Enabled = $true
    $t.Subscription = $Subscription
    $t.Delay = $Delay
    return $t
}

$action = New-ScheduledTaskAction `
    -Execute 'powershell.exe' `
    -Argument "-NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$ScriptPath`""

# 触发器 1：开机登录桌面时
$logonTrigger = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
$logonTrigger.Delay = 'PT3S'

# 触发器 2：网络连接/切换/Wi-Fi 断开重连时 (NetworkProfile Event ID 10000)
$netTrigger = New-EventTrigger `
    -Subscription '<QueryList><Query Id="0" Path="Microsoft-Windows-NetworkProfile/Operational"><Select Path="Microsoft-Windows-NetworkProfile/Operational">*[System[(EventID=10000)]]</Select></Query></QueryList>' `
    -Delay 'PT2S'

# 触发器 3：系统从睡眠/休眠唤醒时 (Power-Troubleshooter Event ID 1)
$wakeTrigger = New-EventTrigger `
    -Subscription '<QueryList><Query Id="0" Path="System"><Select Path="System">*[System[Provider[@Name="Microsoft-Windows-Power-Troubleshooter"] and (EventID=1)]]</Select></Query></QueryList>' `
    -Delay 'PT4S'

$settings = New-ScheduledTaskSettingsSet `
    -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries `
    -StartWhenAvailable `
    -MultipleInstances IgnoreNew `
    -ExecutionTimeLimit (New-TimeSpan -Minutes 2)

Register-ScheduledTask `
    -TaskName $TaskName `
    -Action $action `
    -Trigger @($logonTrigger, $netTrigger, $wakeTrigger) `
    -Settings $settings `
    -Description '在开机登录、睡眠唤醒及网络连接/重连时自动检测校园网并拉起浏览器完成认证' `
    -Force | Select-Object TaskName, State

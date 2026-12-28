param(
    [switch]$ForceOpen
)

$ErrorActionPreference = 'SilentlyContinue'

# ===== 用户配置区（请按自己学校实际情况修改） =====
$Ssid = 'YOUR_WIFI_SSID'
$IpPrefix = '100.'
$PortalBase = 'http://YOUR_PORTAL_HOST/rasHome/dist/login.html'
$AcName = 'YOUR_AC_NAME'
$BrowserProfile = 'Default'
# =================================================

$EdgePath = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
if (-not (Test-Path $EdgePath)) {
    $EdgePath = 'C:\Program Files\Microsoft\Edge\Application\msedge.exe'
}

function Get-WlanIp {
    (Get-NetIPAddress -InterfaceAlias 'WLAN' -AddressFamily IPv4 |
        Where-Object { $_.IPAddress -notlike '169.254.*' } |
        Select-Object -First 1).IPAddress
}

# 等待 WLAN 连接并拿到有效 IPv4（最多 45 秒）
$ip = Get-WlanIp
if (-not $ip) {
    if ($Ssid -and $Ssid -ne 'YOUR_WIFI_SSID') {
        netsh wlan connect name="$Ssid" | Out-Null
    }
    for ($i = 0; $i -lt 22; $i++) {
        Start-Sleep -Seconds 2
        $ip = Get-WlanIp
        if ($ip) { break }
    }
}
if (-not $ip) { exit 0 }

# 直接绑定 WLAN 网卡检测外网连通性（绕过代理/TUN 虚拟网卡）
if (-not $ForceOpen) {
    $res = curl.exe --interface $ip --noproxy "*" -s --max-time 4 http://www.msftconnecttest.com/connecttest.txt
    if ($res -eq 'Microsoft Connect Test') { exit 0 }
}

# 优先使用网关实时 302 跳转地址；失败时回退到配置的兜底地址
$headers = curl.exe --interface $ip --noproxy "*" -sI --max-time 4 http://www.msftconnecttest.com/redirect
$locLine = $headers | Where-Object { $_ -match '^Location:\s*(http://\S+)' } | Select-Object -First 1
if ($locLine -and $locLine -match '^Location:\s*(http://\S+)') {
    $url = $Matches[1].Trim()
} elseif ($ip.StartsWith($IpPrefix) -or $ForceOpen) {
    $url = "${PortalBase}?wlanuserip=${ip}&wlanacname=${AcName}"
} else {
    exit 0
}

Start-Process -FilePath $EdgePath -ArgumentList @("--profile-directory=$BrowserProfile", $url)

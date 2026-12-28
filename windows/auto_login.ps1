param(
    [switch]$ForceOpen
)

$ErrorActionPreference = 'SilentlyContinue'

# ===== 可选配置区（默认开箱即用，一般无需修改） =====
$Ssid = ''                # 可选：开机自动连接的校园网 Wi-Fi 名称（留空则依赖系统“自动连接”）
$IpPrefix = ''            # 可选：限制仅在特定 IP 前缀触发（如 '100.'，留空则自动判断）
$PortalUrl = ''           # 可选：自定义兜底认证页地址（支持 {IP} 占位符，留空则自动跟随网关跳转）
$BrowserPath = ''         # 可选：指定浏览器路径（留空则使用系统默认浏览器）
$BrowserProfile = ''      # 可选：Edge/Chrome 配置文件名（如 'Default'）
# =====================================================

$ProbeUrl = 'http://www.msftconnecttest.com/connecttest.txt'
$RedirectUrl = 'http://www.msftconnecttest.com/redirect'

function Get-WlanIp {
    (Get-NetIPAddress -InterfaceAlias 'WLAN' -AddressFamily IPv4 |
        Where-Object { $_.IPAddress -notlike '169.254.*' } |
        Select-Object -First 1).IPAddress
}

# 等待 WLAN 连接并拿到有效 IPv4（最多 45 秒）
$ip = Get-WlanIp
if (-not $ip) {
    if ($Ssid) {
        netsh wlan connect name="$Ssid" | Out-Null
    }
    for ($i = 0; $i -lt 22; $i++) {
        Start-Sleep -Seconds 2
        $ip = Get-WlanIp
        if ($ip) { break }
    }
}
if (-not $ip) { exit 0 }

if ($IpPrefix -and (-not $ip.StartsWith($IpPrefix)) -and (-not $ForceOpen)) {
    exit 0
}

# 直接绑定 WLAN 网卡检测外网连通性（绕过代理/TUN 虚拟网卡）
if (-not $ForceOpen) {
    $res = curl.exe --interface $ip --noproxy "*" -s --max-time 4 $ProbeUrl
    if ($res -eq 'Microsoft Connect Test') { exit 0 }
}

# 优先读取网关实时 302 跳转地址；其次使用用户自定义地址；最后直接打开跳转探针页
$url = $null
$headers = curl.exe --interface $ip --noproxy "*" -sI --max-time 4 $RedirectUrl
$locLine = $headers | Where-Object { $_ -match '^Location:\s*(https?://\S+)' } | Select-Object -First 1
if ($locLine -and $locLine -match '^Location:\s*(https?://\S+)') {
    $url = $Matches[1].Trim()
} elseif ($PortalUrl) {
    $url = $PortalUrl.Replace('{IP}', $ip)
} elseif ($ForceOpen -or ($headers -and $headers.Count -gt 0)) {
    $url = $RedirectUrl
} else {
    # 完全无响应（例如路由器断网且无认证网关），不乱弹浏览器
    exit 0
}

if ($BrowserPath -and (Test-Path $BrowserPath)) {
    $argsList = @()
    if ($BrowserProfile) { $argsList += "--profile-directory=$BrowserProfile" }
    $argsList += $url
    Start-Process -FilePath $BrowserPath -ArgumentList $argsList
} else {
    Start-Process $url
}

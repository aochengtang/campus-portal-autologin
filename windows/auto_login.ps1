param(
    [switch]$ForceOpen
)

$ErrorActionPreference = 'SilentlyContinue'

# ===== 可选配置区（默认零配置开箱即用，一般无需修改） =====
$Ssid = ''                # 可选：断网时主动连接的 Wi-Fi 名称（留空则依赖系统“自动连接”）
$IpPrefix = ''            # 可选：限制仅在特定 IP 前缀触发（如 '100.'，留空则自动判断）
$PortalUrl = ''           # 可选：自定义兜底认证页地址（支持 {IP} 占位符，留空则跟随网关跳转）
$BrowserPath = ''         # 可选：指定浏览器路径（留空则使用系统默认浏览器）
$BrowserProfile = ''      # 可选：Edge/Chrome 配置文件名（如 'Default'）
# ===========================================================

$ProbeUrl = 'http://www.msftconnecttest.com/connecttest.txt'
$RedirectUrl = 'http://www.msftconnecttest.com/redirect'

$LogDir = Join-Path $env:LOCALAPPDATA 'CampusPortalAutoLogin'
$LogFile = Join-Path $LogDir 'auto_login.log'

function Write-Log([string]$Message) {
    if (-not (Test-Path $LogDir)) {
        New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
    }
    if ((Test-Path $LogFile) -and ((Get-Item $LogFile).Length -gt 32768)) {
        Set-Content -Path $LogFile -Value "=== log rotated $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ===" -Encoding UTF8
    }
    Add-Content -Path $LogFile -Value "$(Get-Date -Format 'MM-dd HH:mm:ss') $Message" -Encoding UTF8
}

function Get-ActiveNetwork {
    $excludePattern = 'Mihomo|Clash|Meta|vEthernet|Loopback|Bluetooth|蓝牙|Tailscale|ZeroTier|WireGuard|TAP|TUN|WSL|Hyper-V|VMware|VirtualBox|nekodrop'
    $upAdapters = Get-NetAdapter | Where-Object {
        $_.Status -eq 'Up' -and
        $_.InterfaceDescription -notmatch $excludePattern -and
        $_.Name -notmatch $excludePattern
    }

    # 优先枚举所有无线网卡（兼容 WLAN、Wi-Fi、WLAN 2 等任意名称），其次回退到有线物理网卡
    $wireless = $upAdapters | Where-Object {
        $_.PhysicalMediaType -match '802\.11|Wireless' -or
        $_.InterfaceDescription -match 'Wi-?Fi|Wireless|802\.11|WLAN' -or
        $_.Name -match 'WLAN|Wi-?Fi'
    }
    $ordered = @($wireless) + @($upAdapters | Where-Object { $wireless -notcontains $_ })

    foreach ($adapter in $ordered) {
        if (-not $adapter) { continue }
        $ipObj = Get-NetIPAddress -InterfaceIndex $adapter.ifIndex -AddressFamily IPv4 |
            Where-Object { $_.IPAddress -notlike '169.254.*' -and $_.IPAddress -ne '127.0.0.1' } |
            Select-Object -First 1
        if ($ipObj) {
            return [PSCustomObject]@{
                Alias = $adapter.Name
                IP    = $ipObj.IPAddress
            }
        }
    }
    return $null
}

# 等待网卡连接并拿到有效 IPv4（最多 30 秒）
$net = Get-ActiveNetwork
if (-not $net) {
    if ($Ssid) {
        Write-Log "未检测到有效网络，尝试连接 Wi-Fi: $Ssid"
        netsh wlan connect name="$Ssid" | Out-Null
    }
    for ($i = 0; $i -lt 15; $i++) {
        Start-Sleep -Seconds 2
        $net = Get-ActiveNetwork
        if ($net) { break }
    }
}
if (-not $net) {
    Write-Log "未检测到已连接的物理网卡/有效 IPv4，退出"
    exit 0
}

$ip = $net.IP
if ($IpPrefix -and (-not $ip.StartsWith($IpPrefix)) -and (-not $ForceOpen)) {
    Write-Log "跳过: 网卡 [$($net.Alias)] IP=$ip 不匹配前缀 $IpPrefix"
    exit 0
}

# 直接绑定物理网卡 IP 检测外网连通性（绕过代理/TUN 虚拟网卡）
if (-not $ForceOpen) {
    $res = curl.exe --interface $ip --noproxy "*" -s --max-time 4 $ProbeUrl
    if ($res -eq 'Microsoft Connect Test') {
        Write-Log "已联网，跳过弹窗 (网卡=$($net.Alias), IP=$ip)"
        exit 0
    }
}

# 优先读取网关实时 302 跳转地址；其次使用自定义地址；最后直接打开探针跳转页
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
    Write-Log "无认证网关响应（纯断网状态），跳过弹窗 (网卡=$($net.Alias), IP=$ip)"
    exit 0
}

Write-Log "未认证，拉起浏览器 (网卡=$($net.Alias), IP=$ip): $url"

if ($BrowserPath -and (Test-Path $BrowserPath)) {
    $argsList = @()
    if ($BrowserProfile) { $argsList += "--profile-directory=$BrowserProfile" }
    $argsList += $url
    Start-Process -FilePath $BrowserPath -ArgumentList $argsList
} else {
    Start-Process $url
}

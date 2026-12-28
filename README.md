# campus-portal-autologin

适用于**带动态环境校验（如瑞数 WAF）/ 首次验证码后浏览器记住状态**的校园网自动登录工具，包含 **Windows 端（PowerShell + 任务计划程序）** 与 **Android Root 端（KernelSU / Magisk / APatch 模块）**。

## 为什么不用纯 HTTP 接口？

部分高校校园网认证页前端启用了动态 JS 环境校验（如瑞数防护），纯 `curl`/Python 请求无法直接通过认证；而只要在真实浏览器完成过一次验证，后续打开认证页即可自动登录。

本项目采用更稳妥、零密码存储的思路：
1. 监听 Wi-Fi 连接到校园网段后，先检测外网连通性（已联网则静默退出，零弹窗）；
2. 未认证时动态获取当前设备的局域网 IP，自动拉起已保存登录状态的真实浏览器打开认证页；
3. Android 端会在检测到联网成功后自动返回原界面，不打扰正常使用。

---

## 目录结构

```text
campus-portal-autologin/
├── windows/
│   ├── auto_login.ps1       # Windows 自动检测并拉起浏览器认证脚本
│   └── install_task.ps1     # 一键注册 Windows 开机登录任务计划
└── android-ksu/
    ├── module.prop          # KernelSU / Magisk 模块元信息
    ├── customize.sh         # 模块安装脚本
    ├── service.sh           # Root 后台守护脚本
    └── build_zip.py         # 一键打包为可刷入的 .zip（强制 LF 换行）
```

---

## 一、Windows 端使用说明

### 1. 修改配置
编辑 `windows/auto_login.ps1` 顶部配置项：

```powershell
$Ssid = 'YOUR_WIFI_SSID'                      # 你的校园网 Wi-Fi 名称
$IpPrefix = '100.'                            # 校园网分配的 IP 前缀（如 100. / 10. / 172.）
$PortalBase = 'http://YOUR_PORTAL_HOST/...'   # 认证页基础地址
$AcName = 'YOUR_AC_NAME'                      # 可选：校园网 AC 参数
```

> 脚本优先读取 `http://www.msftconnecttest.com/redirect` 返回的实时跳转地址，仅在获取失败时回退到上面拼接的兜底地址；并通过 `curl.exe --interface <WLAN_IP> --noproxy "*"` 自动绕过本机代理/TUN 网卡（如 Mihomo / Clash）。

### 2. 注册开机自启
在 PowerShell 中运行：

```powershell
powershell -ExecutionPolicy Bypass -File .\windows\install_task.ps1
```

如需卸载，在 Windows“任务计划程序”中删除 `CampusPortalAutoLogin` 即可。

---

## 二、Android Root 端（KernelSU / Magisk / APatch）

### 1. 修改配置
编辑 `android-ksu/service.sh` 顶部配置项：

```sh
IP_PREFIX="100."                                 # 校园网分配给手机的 IP 前缀
PORTAL_BASE="http://YOUR_PORTAL_HOST/login.html" # 校园网认证页地址
AC_NAME="YOUR_AC_NAME"                           # 校园网 AC 参数
```

### 2. 打包并刷入
运行打包脚本生成模块压缩包：

```bash
python android-ksu/build_zip.py
```

将生成的 `campus_portal_autologin_ksu.zip` 刷入 **KernelSU / Magisk / APatch** 并重启手机即可。

### 特性
- **省电零打扰**：仅在 `wlan0` 获取到校园网段 IP 且该 IP 尚未认证通过时检测；认证成功后记录当前 IP，后续解锁零请求、零弹窗。
- **亮屏与锁屏双覆盖**：亮屏连上立刻触发；锁屏回寝室连上则在解锁瞬间触发。
- **自动返回 + 冷却保护**：联网成功后自动发送返回键切回原界面；若首次在默认浏览器打开需要输入验证码，12 秒未联网则自动进入 60 秒冷却，不打断输入。
- **日志排查**：`/data/local/tmp/campus_autologin.log`

---

## 注意事项

- 请确保已在对应浏览器（Windows 默认 Edge `Default` 配置 / 手机默认浏览器）中完成过**至少一次**校园网登录，使浏览器保留自动登录状态。
- 若手机或电脑开启了全局代理 / TUN，请将校园网认证服务器 IP 与 `www.msftconnecttest.com` 加入直连/绕过规则。

## License

[MIT](./LICENSE)

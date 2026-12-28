# Campus Portal AutoLogin（校园网自动登录工具）

> 专为**校园网网页认证（Captive Portal）**设计的自动登录方案，支持 **Windows 电脑**（PowerShell + 任务计划程序）与 **Android Root 手机**（KernelSU / Magisk / APatch 模块）。

---

## 一、项目介绍

很多高校的校园网每次开机、或手机外出回到宿舍重连 Wi-Fi 后，都需要手动点开网络 → 跳转浏览器认证页才能上网。更麻烦的是，部分学校的认证页前端加了**动态环境校验（如瑞数 WAF）**或**首次验证码机制**，普通的 `curl` / Python 模拟登录脚本根本无法通过。

但这类校园网往往有一个特点：**只要在真实浏览器里完成过一次验证，之后再打开认证页就会自动登录成功。**

本项目利用这一特点，采用**零密码存储、最稳定**的思路实现全自动联网：
- **电脑端（Windows）**：开机进桌面后自动等待 Wi-Fi 连接 → 绕过本机代理检测外网 → 未认证时动态获取当前局域网 IP，自动用已保存登录状态的浏览器打开认证页完成秒登；已联网时静默退出，不乱弹窗。
- **手机端（Android Root）**：通过 KernelSU / Magisk / APatch 后台守护，只在连上校园网段且未认证时触发；亮屏连上立刻认证，锁屏回宿舍则在解锁瞬间认证；登录成功后**自动按返回键切回原界面**，平时零请求、零弹窗、几乎不耗电。

---

## 二、目录结构

```text
campus-portal-autologin/
├── README.md                    # 中文介绍与使用教程
├── LICENSE                      # MIT 开源协议
├── windows/
│   ├── auto_login.ps1           # Windows 自动检测并拉起浏览器认证脚本
│   └── install_task.ps1         # 一键注册 Windows 开机自启任务计划
└── android-ksu/
    ├── module.prop              # KernelSU / Magisk / APatch 模块信息
    ├── customize.sh             # 模块安装脚本
    ├── service.sh               # Root 后台守护脚本
    └── build_zip.py             # 一键打包可刷入的 .zip（强制 LF 换行）
```

---

## 三、准备：获取你学校的认证参数（只需查一次）

在配置之前，先确认你学校的 3 个基础参数：

1. **校园网 Wi-Fi 名称（`Ssid`）**：例如 `Campus-WiFi`、`Dorm-5G` 等。
2. **校园网 IP 前缀（`IpPrefix`）**：连上校园网后，在电脑命令行运行 `ipconfig`（或手机 Wi-Fi 详情里）查看 IPv4 地址，取前一段，例如 `100.`、`10.` 或 `172.`。
3. **认证页网址与参数（`PortalBase`、`AcName`）**：
   - 打开你平时用来登录校园网的浏览器，按 `Ctrl + H` 查看历史记录，找到校园网认证页链接，通常类似：
     `http://123.45.67.89/rasHome/dist/login.html?wlanuserip=100.x.x.x&wlanacname=XXX`
   - 问号 `?` 前面的部分就是 `PortalBase`，`wlanacname=` 后面的部分就是 `AcName`（如果你的认证页没有 `wlanacname` 参数，直接按实际网址格式修改拼接即可）。

> **重要前提**：请先在目标浏览器（电脑端默认 Edge，手机端默认浏览器）中**手动登录并完成一次验证码验证**，确认之后再次打开该网页能自动登录。

---

## 四、Windows 端使用教程

### 第 1 步：下载代码
点击仓库右上角绿色 **`<> Code` → `Download ZIP`** 并解压到任意固定目录（路径不要随意移动，例如 `D:\campus-portal-autologin\`）。

### 第 2 步：修改配置
用记事本或 VS Code 打开 `windows/auto_login.ps1`，修改顶部的配置区：

```powershell
$Ssid = 'YOUR_WIFI_SSID'                      # 改成你的校园网 Wi-Fi 名称
$IpPrefix = '100.'                            # 改成校园网分配的 IP 前缀
$PortalBase = 'http://YOUR_PORTAL_HOST/...'   # 改成你学校的认证页地址
$AcName = 'YOUR_AC_NAME'                      # 改成你学校的 AC 参数
$BrowserProfile = 'Default'                   # Edge 配置名，一般保持 Default 即可
```

> 提示：Windows 脚本会优先请求 `http://www.msftconnecttest.com/redirect` 自动获取网关实时跳转地址，仅在获取失败时回退到上面配置的兜底地址；并已通过 `curl.exe --interface <WLAN_IP> --noproxy "*"` 自动绕过本机代理/TUN 虚拟网卡（如 Mihomo / Clash）。

### 第 3 步：一键注册开机自启
在 `windows` 文件夹空白处右键 → **在终端中打开**（PowerShell），执行：

```powershell
powershell -ExecutionPolicy Bypass -File .\install_task.ps1
```

看到输出 `CampusPortalAutoLogin   Ready` 即表示注册成功，下次重启电脑进桌面 3～10 秒内就会自动完成认证。

### 手动测试与卸载
- **手动强制测试打开认证页**：
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\windows\auto_login.ps1 -ForceOpen
  ```
- **卸载 / 关闭开机自启**：打开 Windows **任务计划程序**，找到 **`CampusPortalAutoLogin`** 右键禁用或删除即可。

---

## 五、Android Root 端使用教程（KernelSU / Magisk / APatch）

### 第 1 步：修改配置
打开 `android-ksu/service.sh`，修改顶部的配置区：

```sh
IP_PREFIX="100."                                 # 改成校园网分配给手机的 IP 前缀
PORTAL_BASE="http://YOUR_PORTAL_HOST/login.html" # 改成你学校的认证页地址
AC_NAME="YOUR_AC_NAME"                           # 改成你学校的 AC 参数
```

### 第 2 步：打包成可刷入的模块包
在电脑上安装 Python 后，于仓库根目录运行：

```bash
python android-ksu/build_zip.py
```

脚本会自动强制转换为 Unix `LF` 换行符（避免在 Windows 上编辑导致安卓无法运行），并生成 `android-ksu/campus_portal_autologin_ksu.zip`。

> 如果你是从 [Releases](https://github.com/aochengtang/campus-portal-autologin/releases) 直接下载的模板 zip，也可以解压修改 `service.sh`（注意保持 **LF** 换行符）后再重新打包。

### 第 3 步：刷入并重启
1. 将生成的 `campus_portal_autologin_ksu.zip` 传到手机；
2. 打开 **KernelSU / KernelSU-Next / Magisk / APatch → 模块 → 安装**，选择该 zip；
3. **重启手机**即可生效。

### 查看运行日志（排查用）
模块日志保存在手机的 `/data/local/tmp/campus_autologin.log`，可通过 Root 终端或 ADB 查看：

```bash
adb shell "su -c 'cat /data/local/tmp/campus_autologin.log'"
```

正常情况下重启连网后会看到类似记录：
```text
未认证，拉起浏览器: http://...
自动登录成功 (IP=100.x.x.x)，返回原界面
```

---

## 六、注意事项与常见问题（FAQ）

1. **为什么第一次自动拉起浏览器后，没有自动登录成功？**
   - 手机之前可能是在“系统 Wi-Fi 认证弹窗”里登录的，而模块拉起的是你的**手机默认浏览器**（两者 Cookie 不互通）。只需在默认浏览器里手动验证登录一次，之后浏览器记住状态即可全自动秒登。
   - 若 12 秒内未检测到联网，手机模块会自动进入 **60 秒冷却期**，不会反复弹窗打断你输入验证码。
2. **电脑或手机常开代理（Mihomo / Clash / Box for Root 等）有影响吗？**
   - Windows 脚本已自动绑定物理 `WLAN` 网卡绕过代理检测；
   - 手机端若开启了全局代理/TUN，建议在代理分流规则里将**校园网认证服务器 IP** 与 **`www.msftconnecttest.com`** 设为 `DIRECT`（直连），避免连通性检测被代理接管。
3. **平时已经在宿舍连上网了，每次解锁手机会弹浏览器吗？**
   - 不会。模块会记住已认证通过的当前 IP，只要没有断开重连或更换 IP，后续解锁**零网络请求、零弹窗**。
4. **清理浏览器缓存 / 更换宿舍 Wi-Fi 后怎么办？**
   - 清理浏览器的 Cookie / 网站数据后，需重新手动登录验证一次；
   - 更换 Wi-Fi 名称或学校网关参数后，修改对应脚本顶部配置即可（Windows 无需重新注册任务计划，手机修改 `/data/adb/modules/campus_portal_autologin/service.sh` 后重启生效）。
5. **免责声明**
   - 本项目不保存、不破解、不绕过任何校园网账号密码或验证机制，仅在设备未联网时自动打开校园网官方认证页，请遵守所在学校的网络使用规定。

---

## License

[MIT](./LICENSE) © aochengtang

# Campus Portal AutoLogin（校园网自动登录工具）

> 专为**校园网网页认证（Captive Portal）**设计的**零配置、开箱即用**自动登录方案，分别提供 **Windows 电脑端** 与 **Android 手机 Root 端** 独立发行包。

> [!IMPORTANT]
> **作者测试环境说明**：本项目目前**仅在电信校园网环境下实测可用**，**联通、移动校园网不可用**（不同运营商认证机制与网页跳转逻辑存在差异，其他运营商环境请勿直接套用，欢迎自行改造或提交 PR）。

---

## 一、快速下载（按设备选对应压缩包）

前往 **[Releases 页面](https://github.com/aochengtang/campus-portal-autologin/releases/latest)** 下载对应文件：

| 适用设备 | 下载文件名 | 安装方式 |
| :--- | :--- | :--- |
| 💻 **Windows 电脑** | **`CampusPortalAutoLogin_Windows_v1.3.0.zip`** | 解压后双击 **`1_Install_AutoLogin.bat`** 一键安装（免配置） |
| 📱 **Android 手机（Root）** | **`CampusPortalAutoLogin_Android_KSU_v1.3.0.zip`** | **不要解压**，直接在 KernelSU / Magisk / APatch 刷入并重启（免配置） |

---

## 二、项目介绍

很多高校的校园网每次开机、睡眠唤醒或手机回到宿舍重连 Wi-Fi 后，都需要手动点开网络 → 跳转浏览器认证页才能上网；部分学校的认证页还加了**动态环境校验（如瑞数 WAF）**或**首次验证码机制**，普通的 `curl` / Python 模拟登录脚本无法通过。

但只要在真实浏览器里完成过一次验证，之后再打开认证页就会自动登录成功。本项目采用**零密码存储、零配置开箱即用**的思路：

- **Windows 电脑端**：
  - 自动枚举本机无线网卡（兼容 `WLAN`、`Wi-Fi`、`WLAN 2` 等任意名称，并回退支持有线物理网卡），自动绕过 Mihomo / Clash 等代理虚拟网卡检测外网；
  - 支持 **开机登录 + 睡眠唤醒 + 网络连接/切换/断开重连** 多事件自动触发；
  - 内置运行日志（`%LOCALAPPDATA%\CampusPortalAutoLogin\auto_login.log`），排查一目了然。
- **Android Root 端（KernelSU / Magisk / APatch）**：
  - 默认零配置自动适配大多数高校认证网关；
  - **防 5G / 移动数据抢路由**：探活与拉起浏览器期间通过 `ip rule` 临时将探测与认证页流量强制绑定到 `wlan0` 路由表，彻底解决开着 5G 回宿舍时探活走了 5G 导致误判“已联网”或浏览器走 5G 打不开认证页的问题；
  - **会话过期自动重登**：已联网状态下低功耗休眠（每 30 秒检查 IP、不调 `dumpsys`），默认每 10 分钟强制走 `wlan0` 探活一次，即使 IP 未变但校园网会话过期也会自动重登；
  - **防误退保护**：仅在浏览器确实由模块拉起、且登录完成时仍停留在当前前台时才自动按返回键，不会误退你正在看的应用或原有浏览器标签页。

---

## 三、💻 Windows 电脑端使用教程（零配置）

> **前提**：校园网 Wi-Fi 已勾选“自动连接”，且已在你的**系统默认浏览器**（Edge / Chrome 等）里手动完成过一次验证登录。

### 安装步骤
1. 从 [Releases](https://github.com/aochengtang/campus-portal-autologin/releases/latest) 下载 **`CampusPortalAutoLogin_Windows_v1.3.0.zip`**，解压到固定目录（例如 `D:\CampusPortalAutoLogin\`，安装后请勿移动或删除该文件夹）；
2. 双击 **`1_Install_AutoLogin.bat`**，看到 `[成功]` 提示即可关闭窗口。

### 快捷脚本与日志
- **`1_Install_AutoLogin.bat`**：一键注册任务计划（开机登录 / 睡眠唤醒 / 网络重连自动触发）
- **`2_Test_Now.bat`**：手动强制测试打开校园网认证页
- **`3_Uninstall.bat`**：一键卸载任务计划
- **排查日志**：`%LOCALAPPDATA%\CampusPortalAutoLogin\auto_login.log`（超过 32KB 自动轮转）

### 可选自定义配置（一般无需修改）
如需自定义参数，编辑 `auto_login.ps1` 顶部配置区（修改后无需重新安装）：

```powershell
$Ssid = ''                # 可选：断网时主动连接的 Wi-Fi 名称（留空则依赖系统“自动连接”）
$IpPrefix = ''            # 可选：限制仅在特定 IP 前缀触发（如 '100.'，留空则自动判断）
$PortalUrl = ''           # 可选：自定义兜底认证页地址（支持 {IP} 占位符，留空则跟随网关跳转）
$BrowserPath = ''         # 可选：指定浏览器可执行文件路径（留空则用系统默认浏览器）
$BrowserProfile = ''      # 可选：Edge/Chrome 配置文件名（如 'Default'）
```

---

## 四、📱 Android 手机 Root 端使用教程（零配置）

> **前提**：先在**手机默认浏览器**（小米浏览器 / Chrome / Edge 等）里手动完成过一次验证登录。

### 安装步骤
1. 从 [Releases](https://github.com/aochengtang/campus-portal-autologin/releases/latest) 下载 **`CampusPortalAutoLogin_Android_KSU_v1.3.0.zip`**（**不要解压**）；
2. 打开 **KernelSU / KernelSU-Next / Magisk / APatch → 模块 → 安装**，选择该 zip 并**重启手机**即可。

### 查看运行日志（排查用）
日志路径：`/data/local/tmp/campus_autologin.log`（超过 32KB 自动轮转）

```bash
adb shell "su -c 'cat /data/local/tmp/campus_autologin.log'"
```

### 可选外置配置（一般无需创建，模块升级不丢失）
如果学校网关不劫持 `http://www.msftconnecttest.com/redirect`，或你想调整复查间隔、限定网段，新建 `/data/adb/campus_autologin.conf` 写入需要的项后重启即可：

```sh
IP_PREFIX=""                                         # 可选：限制触发网段（如 "100."，留空=所有 Wi-Fi）
PORTAL_URL="http://www.msftconnecttest.com/redirect" # 可选：自定义认证页地址，支持 {IP} 占位符
PROBE_URL="http://www.msftconnecttest.com/connecttest.txt"
AUTO_BACK="1"                                        # 1=浏览器由模块拉起且仍在前台时自动返回，0=不自动返回
COOLDOWN_SEC="60"                                    # 未自动认证成功时的冷却秒数
RECHECK_SEC="600"                                    # 已联网后的会话过期复查间隔（秒，默认 600 = 10 分钟）
```

---

## 五、注意事项与常见问题（FAQ）

1. **为什么手机第一次自动拉起浏览器后没有自动登录？**
   - 以前可能是在安卓“系统 Wi-Fi 认证弹窗”里登录的，而模块拉起的是**手机默认浏览器**（两者 Cookie 不互通）。在默认浏览器里手动验证一次后，之后就会全自动秒登。
   - 若 12 秒内未检测到联网，模块会自动进入冷却期（默认 60 秒），不会反复弹窗打断输入。
2. **开着代理软件（Mihomo / Clash / Box for Root 等）有影响吗？**
   - Windows 端已自动过滤代理虚拟网卡并绑定物理网卡 IP 探活；
   - 手机端若开启全局代理/TUN，请在代理分流规则里将**校园网认证服务器 IP** 与 **`www.msftconnecttest.com`** 设为 `DIRECT`（直连）。
3. **连家里 Wi-Fi 或纯断网 Wi-Fi 会乱弹浏览器吗？**
   - 不会。已联网时电脑端静默退出，手机端进入低功耗休眠；无认证网关响应的纯断网 Wi-Fi 也会跳过弹窗。
4. **免责声明**
   - 本项目不保存、不破解、不绕过任何校园网账号密码或验证机制，仅在设备未联网时自动打开校园网官方认证页，请遵守所在学校的网络使用规定。

---

## License

[MIT](./LICENSE) © aochengtang

# Campus Portal AutoLogin（校园网自动登录工具）

> 专为**校园网网页认证（Captive Portal）**设计的**开箱即用**自动登录方案，支持 **Windows 电脑**（PowerShell + 任务计划程序）与 **Android Root 手机**（KernelSU / Magisk / APatch 模块）。

---

## 一、项目介绍

很多高校的校园网每次开机、或手机外出回到宿舍重连 Wi-Fi 后，都需要手动点开网络 → 跳转浏览器认证页才能上网。更麻烦的是，部分学校的认证页前端加了**动态环境校验（如瑞数 WAF）**或**首次验证码机制**，普通的 `curl` / Python 模拟登录脚本根本无法通过。

但这类校园网往往有一个特点：**只要在真实浏览器里完成过一次验证，之后再打开认证页就会自动登录成功。**

本项目利用这一特点，采用**零密码存储、零配置开箱即用**的思路实现全自动联网：
- **电脑端（Windows）**：开机进桌面后自动等待 Wi-Fi 连接 → 直接绑定物理 WLAN 网卡绕过代理检测外网 → 未认证时自动读取网关跳转地址并用默认浏览器打开认证页完成秒登；已联网或无认证网关时静默退出，不乱弹窗。
- **手机端（Android Root）**：提供**可直接刷入的 Release 发行包**（兼容 KernelSU / KernelSU-Next / Magisk / APatch），默认零配置自动适配大多数高校校园网；亮屏连上立刻认证，锁屏回宿舍则在解锁瞬间认证；登录成功后**自动按返回键切回原界面**，平时零请求、零弹窗、几乎不耗电。

---

## 二、目录结构

```text
campus-portal-autologin/
├── README.md                    # 中文介绍与使用教程
├── LICENSE                      # MIT 开源协议
├── windows/
│   ├── auto_login.ps1           # Windows 自动检测并拉起浏览器认证脚本
│   └── install_task.ps1         # 一键注册 / 卸载 Windows 开机自启任务计划
└── android-ksu/
    ├── module.prop              # KernelSU / Magisk / APatch 模块信息
    ├── customize.sh             # 模块安装脚本
    ├── service.sh               # Root 后台守护脚本（默认开箱即用）
    └── build_zip.py             # 一键打包可刷入的 .zip（强制 LF 换行）
```

---

## 三、Android Root 端使用教程（直接刷入，零配置）

> **使用前提**：先在你的**手机默认浏览器**（小米浏览器 / Chrome / Edge 等）里手动登录并验证过一次校园网，确保浏览器已记住自动登录状态。

### 第 1 步：下载可直接刷入的模块包
前往本仓库的 **[Releases 页面](https://github.com/aochengtang/campus-portal-autologin/releases)**，下载最新版本的 **`campus_portal_autologin_ksu_v1.1.0.zip`**（无需解压，直接可用）。

### 第 2 步：手动刷入并重启
1. 打开 **KernelSU / KernelSU-Next / Magisk / APatch → 模块 → 安装**；
2. 选择刚下载的 `campus_portal_autologin_ksu_v1.1.0.zip`；
3. 等待安装完成后**重启手机**即可生效。

### 第 3 步：查看运行日志（可选排查）
模块日志保存在 `/data/local/tmp/campus_autologin.log`（超过 32KB 自动轮转截断，不占空间），可通过 Root 终端或 ADB 查看：

```bash
adb shell "su -c 'cat /data/local/tmp/campus_autologin.log'"
```

正常情况下重启连网后会看到：
```text
未认证，拉起浏览器: http://www.msftconnecttest.com/redirect
自动登录成功 (IP=100.x.x.x)
```

### 进阶：自定义参数（仅特殊校园网需要，无需重新打包）
默认配置已自动适配绝大多数会劫持 `http://www.msftconnecttest.com/redirect` 的高校网关。如果你的学校网关不会自动跳转，或者只想限定某个 IP 网段触发，直接新建 `/data/adb/campus_autologin.conf` 写入以下任意项后重启即可（升级模块时配置不会丢失）：

```sh
IP_PREFIX="100."                                                        # 仅在 100.x.x.x 网段触发
PORTAL_URL="http://你的认证页/login.html?wlanuserip={IP}&wlanacname=XXX" # {IP} 会自动替换为当前手机 IP
AUTO_BACK="1"                                                           # 1=认证后自动返回，0=停留在浏览器
COOLDOWN_SEC="60"                                                       # 认证未完成时的冷却秒数
```

---

## 四、Windows 端使用教程（开箱即用）

> **使用前提**：
> 1. 校园网 Wi-Fi 已勾选 Windows 的“自动连接”；
> 2. 已在你的**系统默认浏览器**（Edge / Chrome 等）里手动登录并验证过一次校园网。

### 第 1 步：下载并解压
点击仓库右上角绿色 **`<> Code` → `Download ZIP`**，解压到固定目录（例如 `D:\campus-portal-autologin\`，注册任务后请勿移动该文件夹）。

### 第 2 步：一键注册开机自启
打开解压后的 `windows` 文件夹，在空白处右键 → **在终端中打开**（PowerShell），执行：

```powershell
powershell -ExecutionPolicy Bypass -File .\install_task.ps1
```

看到输出 `CampusPortalAutoLogin   Ready` 即注册成功。下次重启电脑进桌面 3～10 秒内会自动完成校园网认证。

### 手动测试与一键卸载
- **手动强制测试打开认证页**：
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\windows\auto_login.ps1 -ForceOpen
  ```
- **一键卸载开机自启**：
  ```powershell
  powershell -ExecutionPolicy Bypass -File .\windows\install_task.ps1 -Uninstall
  ```

### 可选配置
如需指定开机自动连接的 Wi-Fi 名称、特定浏览器（如指定 Edge 的 `Default` 配置）或自定义兜底认证页，直接编辑 `windows/auto_login.ps1` 顶部的配置区即可（修改后无需重新注册任务计划）。

---

## 五、注意事项与常见问题（FAQ）

1. **为什么手机第一次自动拉起浏览器后，没有自动登录成功？**
   - 以前可能是在安卓“系统 Wi-Fi 认证弹窗”里登录的，而模块拉起的是**手机默认浏览器**（两者 Cookie 不互通）。只需在默认浏览器里手动验证登录一次，之后浏览器记住状态即可全自动秒登。
   - 若 12 秒内未检测到联网，模块会自动进入 **60 秒冷却期**，不会反复弹窗打断你输入验证码。
2. **电脑或手机常开代理（Mihomo / Clash / Box for Root 等）有影响吗？**
   - Windows 脚本已自动绑定物理 `WLAN` 网卡（`curl --interface`）绕过代理检测；
   - 手机端若开启了全局代理/TUN，请在代理分流规则里将**校园网认证服务器 IP** 与 **`www.msftconnecttest.com`** 设为 `DIRECT`（直连），避免连通性检测被代理接管。
3. **连家里 Wi-Fi 或平时已在宿舍连上网时，会乱弹浏览器吗？**
   - 不会。只要检测联网成功，脚本会记住当前已认证的 IP，之后解锁手机**零请求、零弹窗**；如果是纯断网且无认证网关的 Wi-Fi，也会跳过弹窗。
4. **清理浏览器缓存后失效怎么办？**
   - 清理浏览器的 Cookie / 网站数据后，重新手动登录验证一次即可恢复自动登录。
5. **免责声明**
   - 本项目不保存、不破解、不绕过任何校园网账号密码或验证机制，仅在设备未联网时自动打开校园网官方认证页，请遵守所在学校的网络使用规定。

---

## License

[MIT](./LICENSE) © aochengtang

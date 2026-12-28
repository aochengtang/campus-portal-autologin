# Campus Portal AutoLogin（校园网自动登录工具）

> 专为**校园网网页认证（Captive Portal）**设计的**开箱即用、一键免配置**自动登录方案，分别提供 **Windows 电脑端** 与 **Android 手机 Root 端** 独立发行包。

---

## 一、快速下载（请按设备选对应压缩包，切勿混淆）

前往 **[Releases 页面](https://github.com/aochengtang/campus-portal-autologin/releases/latest)** 按你的设备下载对应文件：

| 适用设备 | 下载文件名 | 安装方式 |
| :--- | :--- | :--- |
| 💻 **Windows 电脑** | **`CampusPortalAutoLogin_Windows_v1.1.0.zip`** | 解压后双击 **`1_Install_AutoLogin.bat`** 一键安装 |
| 📱 **Android 手机（Root）** | **`CampusPortalAutoLogin_Android_KSU_v1.1.0.zip`** | **无需解压**，直接在 KernelSU / Magisk / APatch 刷入并重启 |

---

## 二、项目介绍

很多高校的校园网每次开机、或手机外出回到宿舍重连 Wi-Fi 后，都需要手动点开网络 → 跳转浏览器认证页才能上网。部分学校的认证页前端加了**动态环境校验（如瑞数 WAF）**或**首次验证码机制**，普通的 `curl` / Python 模拟登录脚本无法通过。

但这类校园网通常有一个特点：**只要在真实浏览器里完成过一次验证，之后再打开认证页就会自动登录成功。**

本项目采用**零密码存储、开箱即用**的思路：
- **电脑端（Windows）**：开机进桌面后自动等待 Wi-Fi 连接 → 直接绑定物理 WLAN 网卡绕过代理检测外网 → 未认证时自动跟随网关跳转并用系统默认浏览器打开认证页完成秒登；已联网或无认证网关时静默退出，不乱弹窗。
- **手机端（Android Root）**：后台守护进程仅在连上 Wi-Fi 且未认证时触发；亮屏连上立刻认证，锁屏回宿舍则在解锁瞬间认证；登录成功后**自动按返回键切回原界面**，平时零请求、零弹窗、几乎不耗电。

---

## 三、💻 Windows 电脑端使用教程（一键免配置）

> **使用前提**：
> 1. 校园网 Wi-Fi 已勾选 Windows 的“自动连接”；
> 2. 已在你的**系统默认浏览器**（Edge / Chrome 等）里手动登录并验证过一次校园网。

### 安装步骤（仅需 2 步）
1. 在 [Releases](https://github.com/aochengtang/campus-portal-autologin/releases/latest) 下载 **`CampusPortalAutoLogin_Windows_v1.1.0.zip`**，解压到一个固定目录（例如 `D:\CampusPortalAutoLogin\`，**安装后请勿移动或删除该文件夹**）；
2. 双击 **`1_Install_AutoLogin.bat`**，看到 `[成功] 已开启开机自动登录！` 即可关闭窗口。

### 附带快捷脚本说明
- **`1_Install_AutoLogin.bat`**：一键注册开机自启任务（登录桌面后 3 秒后台运行，插电或用电池均生效）
- **`2_Test_Now.bat`**：随时手动强制测试打开校园网认证页
- **`3_Uninstall.bat`**：一键卸载开机自启任务

> **可选自定义**：如果少数学校网关不会自动劫持跳转，或想指定特定浏览器/Wi-Fi 名称，可右键编辑 `auto_login.ps1` 顶部的配置区（修改后无需重新安装）。

---

## 四、📱 Android 手机 Root 端使用教程（直接刷入，免配置）

> **使用前提**：先在你的**手机默认浏览器**（小米浏览器 / Chrome / Edge 等）里手动登录并验证过一次校园网，确保浏览器已记住自动登录状态。

### 安装步骤（仅需 2 步）
1. 在 [Releases](https://github.com/aochengtang/campus-portal-autologin/releases/latest) 下载 **`CampusPortalAutoLogin_Android_KSU_v1.1.0.zip`**（**不要解压**）；
2. 打开 **KernelSU / KernelSU-Next / Magisk / APatch → 模块 → 安装**，选择该 zip 并**重启手机**即可生效。

### 查看运行日志（可选排查）
日志保存在 `/data/local/tmp/campus_autologin.log`（超过 32KB 自动截断，不占空间）：

```bash
adb shell "su -c 'cat /data/local/tmp/campus_autologin.log'"
```

### 进阶：外置自定义配置（仅特殊校园网需要，无需重新打包）
如学校网关不拦截 `msftconnecttest.com/redirect`，或只想限定某个 IP 网段触发，新建 `/data/adb/campus_autologin.conf` 写入以下任意项后重启即可（模块升级不丢配置）：

```sh
IP_PREFIX="100."                                                        # 仅在 100.x.x.x 网段触发
PORTAL_URL="http://你的认证页/login.html?wlanuserip={IP}&wlanacname=XXX" # {IP} 自动替换为当前手机 IP
AUTO_BACK="1"                                                           # 1=认证后自动返回，0=停留在浏览器
COOLDOWN_SEC="60"                                                       # 认证未完成时的冷却秒数
```

---

## 五、注意事项与常见问题（FAQ）

1. **为什么手机第一次自动拉起浏览器后，没有自动登录成功？**
   - 以前可能是在安卓“系统 Wi-Fi 认证弹窗”里登录的，而模块拉起的是**手机默认浏览器**（两者 Cookie 不互通）。只需在默认浏览器里手动验证登录一次，之后浏览器记住状态即可全自动秒登。
   - 若 12 秒内未检测到联网，模块会自动进入 **60 秒冷却期**，不会反复弹窗打断你输入验证码。
2. **电脑或手机常开代理（Mihomo / Clash / Box for Root 等）有影响吗？**
   - Windows 脚本已自动绑定物理 `WLAN` 网卡（`curl --interface`）绕过代理检测；
   - 手机端若开启了全局代理/TUN，请在代理分流规则里将**校园网认证服务器 IP** 与 **`www.msftconnecttest.com`** 设为 `DIRECT`（直连）。
3. **连家里 Wi-Fi 或平时已在宿舍连上网时，会乱弹浏览器吗？**
   - 不会。已联网时电脑端静默退出，手机端记住当前已认证 IP 后**零请求、零弹窗**；纯断网且无认证网关的 Wi-Fi 也会跳过弹窗。
4. **清理浏览器缓存后失效怎么办？**
   - 清理 Cookie / 网站数据后，重新手动登录验证一次即可恢复自动登录。
5. **免责声明**
   - 本项目不保存、不破解、不绕过任何校园网账号密码或验证机制，仅在设备未联网时自动打开校园网官方认证页，请遵守所在学校的网络使用规定。

---

## License

[MIT](./LICENSE) © aochengtang

#!/system/bin/sh
# Campus Portal AutoLogin v1.2.0 - KernelSU / Magisk / APatch 后台守护脚本
# 默认零配置开箱即用；如需自定义参数，可创建 /data/adb/campus_autologin.conf

# ===== 默认参数（可被 /data/adb/campus_autologin.conf 覆盖） =====
IP_PREFIX=""                                         # 留空=自动适配所有 Wi-Fi；可填如 "100." 仅限特定网段
PORTAL_URL="http://www.msftconnecttest.com/redirect" # 默认走网关自动跳转；支持 {IP} 占位符
PROBE_URL="http://www.msftconnecttest.com/connecttest.txt"
AUTO_BACK="1"                                        # 1=仅当浏览器由模块拉起且仍在当前前台时自动返回，0=不自动返回
COOLDOWN_SEC="60"                                    # 未自动认证成功时的冷却秒数（防打扰输验证码）
RECHECK_SEC="600"                                    # 已认证状态下的会话过期复查间隔（默认 600 秒 = 10 分钟）
# =================================================================

CONF="/data/adb/campus_autologin.conf"
LOG="/data/local/tmp/campus_autologin.log"

[ -f "$CONF" ] && . "$CONF"

while [ "$(getprop sys.boot_completed)" != "1" ]; do
    sleep 3
done
sleep 5

BB=""
for p in /data/adb/ksu/bin/busybox /data/adb/ap/bin/busybox /data/adb/magisk/busybox; do
    if [ -x "$p" ]; then
        BB="$p"
        break
    fi
done

log() {
    if [ -f "$LOG" ] && [ "$(wc -c < "$LOG" 2>/dev/null || echo 0)" -gt 32768 ]; then
        echo "=== log rotated $(date) ===" > "$LOG"
    fi
    echo "$(date '+%m-%d %H:%M:%S') $1" >> "$LOG"
}

echo "=== campus_portal_autologin v1.2.0 started $(date) ===" > "$LOG"

get_wlan_ip() {
    ip -4 addr show wlan0 2>/dev/null | sed -n 's/.*inet \([0-9.]*\)\/.*/\1/p' | head -n 1
}

is_screen_awake() {
    dumpsys power 2>/dev/null | grep -q "mWakefulness=Awake"
}

is_screen_unlocked() {
    is_screen_awake || return 1
    if dumpsys trust 2>/dev/null | grep -q "deviceLocked=0"; then
        return 0
    fi
    if dumpsys window 2>/dev/null | grep -q "isStatusBarKeyguard=false"; then
        return 0
    fi
    dumpsys window 2>/dev/null | grep -q "mShowingLockscreen=false"
}

get_top_pkg() {
    # 兼容 Android 10~15 / HyperOS (topResumedActivity / mResumedActivity / ResumedActivity / mFocusedApp)
    pkg="$(dumpsys activity activities 2>/dev/null |
        grep -m 1 -E 'topResumedActivity=|ResumedActivity:' |
        sed -n 's/.* \([A-Za-z0-9_.]*\)\/[^ ]*.*/\1/p')"
    if [ -z "$pkg" ]; then
        pkg="$(dumpsys window 2>/dev/null |
            grep -m 1 'mFocusedApp=' |
            sed -n 's/.* \([A-Za-z0-9_.]*\)\/[^ ]*.*/\1/p')"
    fi
    printf '%s' "$pkg"
}

http_get() {
    if [ -n "$BB" ]; then
        "$BB" wget -q -T 4 -O - "$1" 2>/dev/null
    elif command -v curl >/dev/null 2>&1; then
        curl --noproxy '*' -s --max-time 4 "$1" 2>/dev/null
    else
        return 1
    fi
}

check_online() {
    res="$(http_get "$PROBE_URL")"
    [ "$res" = "Microsoft Connect Test" ]
}

has_captive_portal() {
    if [ -n "$BB" ]; then
        out="$("$BB" wget -S --spider -T 4 "$PROBE_URL" 2>&1)"
        echo "$out" | grep -q "HTTP/"
    elif command -v curl >/dev/null 2>&1; then
        code="$(curl --noproxy '*' -s -o /dev/null -w '%{http_code}' --max-time 4 "$PROBE_URL" 2>/dev/null)"
        [ -n "$code" ] && [ "$code" != "000" ]
    else
        return 0
    fi
}

LAST_OK_IP=""
LAST_OK_TS=0
COOLDOWN_UNTIL=0

while true; do
    IP="$(get_wlan_ip)"

    # 未连接 Wi-Fi：低频休眠 15s，不调用 dumpsys，不发网络请求
    if [ -z "$IP" ]; then
        LAST_OK_IP=""
        LAST_OK_TS=0
        sleep 15
        continue
    fi

    # 若配置了 IP_PREFIX，则仅在匹配网段触发
    if [ -n "$IP_PREFIX" ]; then
        case "$IP" in
            ${IP_PREFIX}*) ;;
            *)
                LAST_OK_IP=""
                LAST_OK_TS=0
                sleep 15
                continue
                ;;
        esac
    fi

    NOW="$(date +%s)"

    # 已联网状态：低频休眠 30s（零 dumpsys、零网络）；每 RECHECK_SEC 复查一次防止会话过期
    if [ "$IP" = "$LAST_OK_IP" ]; then
        if [ "$(( NOW - LAST_OK_TS ))" -lt "$RECHECK_SEC" ]; then
            sleep 30
            continue
        fi
        # 到达定时复查时间：静默探活，仍在线则续期；已过期则清空 LAST_OK_IP 触发重登
        if check_online; then
            LAST_OK_TS="$NOW"
            sleep 30
            continue
        else
            log "检测到校园网会话过期 (IP=$IP)，准备重新认证"
            LAST_OK_IP=""
            LAST_OK_TS=0
        fi
    fi

    if [ "$NOW" -lt "$COOLDOWN_UNTIL" ]; then
        sleep 10
        continue
    fi

    # 未认证状态：息屏/锁屏时降低 dumpsys 频率至 10s
    if ! is_screen_unlocked; then
        sleep 10
        continue
    fi

    sleep 2

    if check_online; then
        LAST_OK_IP="$IP"
        LAST_OK_TS="$(date +%s)"
        log "已联网 (IP=$IP)"
        sleep 30
        continue
    fi

    if ! has_captive_portal; then
        log "无认证网关响应，跳过弹窗 (IP=$IP)"
        COOLDOWN_UNTIL="$(( $(date +%s) + COOLDOWN_SEC ))"
        sleep 10
        continue
    fi

    BEFORE_PKG="$(get_top_pkg)"
    TARGET_URL="$(printf '%s' "$PORTAL_URL" | sed "s/{IP}/$IP/g")"
    log "未认证，拉起浏览器 (原前台=$BEFORE_PKG): $TARGET_URL"
    am start --user 0 -a android.intent.action.VIEW -d "$TARGET_URL" >/dev/null 2>&1

    # 记录被拉起的浏览器包名
    sleep 1
    LAUNCHED_PKG="$(get_top_pkg)"

    OK=0
    for i in 1 2 3 4 5 6; do
        sleep 2
        if check_online; then
            OK=1
            break
        fi
    done

    if [ "$OK" = "1" ]; then
        LAST_OK_IP="$IP"
        LAST_OK_TS="$(date +%s)"
        if [ "$AUTO_BACK" = "1" ] && [ -n "$LAUNCHED_PKG" ] && [ "$BEFORE_PKG" != "$LAUNCHED_PKG" ]; then
            CURRENT_PKG="$(get_top_pkg)"
            if [ "$CURRENT_PKG" = "$LAUNCHED_PKG" ]; then
                log "自动登录成功 (IP=$IP)，浏览器仍在前台，返回原界面"
                input keyevent 4 >/dev/null 2>&1
            else
                log "自动登录成功 (IP=$IP)，用户已切换至 $CURRENT_PKG，不执行返回"
            fi
        else
            log "自动登录成功 (IP=$IP)，跳过自动返回 (原前台=$BEFORE_PKG)"
        fi
    else
        log "12秒内未检测到联网，进入${COOLDOWN_SEC}秒冷却"
        COOLDOWN_UNTIL="$(( $(date +%s) + COOLDOWN_SEC ))"
    fi

    sleep 10
done

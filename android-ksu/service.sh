#!/system/bin/sh
# Campus Portal AutoLogin v1.1.0 - KernelSU / Magisk / APatch 后台守护脚本
# 默认零配置开箱即用；如需自定义参数，可创建 /data/adb/campus_autologin.conf

# ===== 默认参数（可被 /data/adb/campus_autologin.conf 覆盖） =====
IP_PREFIX=""                                        # 留空=自动适配所有 Wi-Fi；可填如 "100." 仅限特定网段
PORTAL_URL="http://www.msftconnecttest.com/redirect" # 默认走网关自动跳转；支持 {IP} 占位符
PROBE_URL="http://www.msftconnecttest.com/connecttest.txt"
AUTO_BACK="1"                                       # 1=认证成功后自动按返回键，0=不自动返回
COOLDOWN_SEC="60"                                   # 未自动认证成功时的冷却秒数（防打扰输验证码）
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
    # 防止长期不重启导致日志无限增长（超过 32KB 自动截断）
    if [ -f "$LOG" ] && [ "$(wc -c < "$LOG" 2>/dev/null || echo 0)" -gt 32768 ]; then
        echo "=== log rotated $(date) ===" > "$LOG"
    fi
    echo "$(date '+%m-%d %H:%M:%S') $1" >> "$LOG"
}

echo "=== campus_portal_autologin v1.1.0 started $(date) ===" > "$LOG"

get_wlan_ip() {
    ip -4 addr show wlan0 2>/dev/null | sed -n 's/.*inet \([0-9.]*\)\/.*/\1/p' | head -n 1
}

is_screen_unlocked() {
    dumpsys power 2>/dev/null | grep -q "mWakefulness=Awake" || return 1
    if dumpsys trust 2>/dev/null | grep -q "deviceLocked=0"; then
        return 0
    fi
    if dumpsys window 2>/dev/null | grep -q "isStatusBarKeyguard=false"; then
        return 0
    fi
    dumpsys window 2>/dev/null | grep -q "mShowingLockscreen=false"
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
    # 有 HTTP 响应（如 302 跳转页或认证 HTML）说明存在认证网关，避免在纯断网 Wi-Fi 上误弹浏览器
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
COOLDOWN_UNTIL=0

while true; do
    IP="$(get_wlan_ip)"

    # 未连接 Wi-Fi 或无有效 IP 时重置状态
    if [ -z "$IP" ]; then
        LAST_OK_IP=""
        sleep 5
        continue
    fi

    # 如果配置了 IP_PREFIX，则仅在匹配网段触发
    if [ -n "$IP_PREFIX" ]; then
        case "$IP" in
            ${IP_PREFIX}*) ;;
            *)
                LAST_OK_IP=""
                sleep 5
                continue
                ;;
        esac
    fi

    # 当前 IP 已验证联网，静默跳过（零网络请求）
    if [ "$IP" = "$LAST_OK_IP" ]; then
        sleep 5
        continue
    fi

    NOW="$(date +%s)"
    if [ "$NOW" -lt "$COOLDOWN_UNTIL" ]; then
        sleep 5
        continue
    fi

    if ! is_screen_unlocked; then
        sleep 3
        continue
    fi

    sleep 2

    if check_online; then
        LAST_OK_IP="$IP"
        log "已联网 (IP=$IP)"
        sleep 5
        continue
    fi

    if ! has_captive_portal; then
        log "无认证网关响应，跳过弹窗 (IP=$IP)"
        COOLDOWN_UNTIL="$(( $(date +%s) + COOLDOWN_SEC ))"
        sleep 5
        continue
    fi

    TARGET_URL="$(printf '%s' "$PORTAL_URL" | sed "s/{IP}/$IP/g")"
    log "未认证，拉起浏览器: $TARGET_URL"
    am start --user 0 -a android.intent.action.VIEW -d "$TARGET_URL" >/dev/null 2>&1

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
        log "自动登录成功 (IP=$IP)"
        if [ "$AUTO_BACK" = "1" ]; then
            sleep 1
            input keyevent 4 >/dev/null 2>&1
        fi
    else
        log "12秒内未检测到联网，进入${COOLDOWN_SEC}秒冷却"
        COOLDOWN_UNTIL="$(( $(date +%s) + COOLDOWN_SEC ))"
    fi

    sleep 5
done

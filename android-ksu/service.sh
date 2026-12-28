#!/system/bin/sh
# Campus Portal AutoLogin - KernelSU / Magisk / APatch 后台守护脚本

# ===== 用户配置区（请按自己学校实际情况修改） =====
IP_PREFIX="100."
PORTAL_BASE="http://YOUR_PORTAL_HOST/rasHome/dist/login.html"
AC_NAME="YOUR_AC_NAME"
# =================================================

LOG="/data/local/tmp/campus_autologin.log"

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
    echo "$(date '+%m-%d %H:%M:%S') $1" >> "$LOG"
}

echo "=== campus_portal_autologin started $(date) ===" > "$LOG"

get_wlan_ip() {
    ip -4 addr show wlan0 2>/dev/null | sed -n 's/.*inet \([0-9.]*\)\/.*/\1/p' | head -n 1
}

is_screen_unlocked() {
    dumpsys power 2>/dev/null | grep -q "mWakefulness=Awake" || return 1
    if dumpsys trust 2>/dev/null | grep -q "deviceLocked=0"; then
        return 0
    fi
    dumpsys window 2>/dev/null | grep -q "isStatusBarKeyguard=false"
}

check_online() {
    if [ -n "$BB" ]; then
        res="$("$BB" wget -q -T 4 -O - "http://www.msftconnecttest.com/connecttest.txt" 2>/dev/null)"
    elif command -v curl >/dev/null 2>&1; then
        res="$(curl --noproxy '*' -s --max-time 4 "http://www.msftconnecttest.com/connecttest.txt" 2>/dev/null)"
    else
        return 1
    fi
    [ "$res" = "Microsoft Connect Test" ]
}

LAST_OK_IP=""
COOLDOWN_UNTIL=0

while true; do
    IP="$(get_wlan_ip)"

    case "$IP" in
        ${IP_PREFIX}*) ;;
        *)
            LAST_OK_IP=""
            sleep 5
            continue
            ;;
    esac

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

    URL="${PORTAL_BASE}?wlanuserip=${IP}&wlanacname=${AC_NAME}"
    log "未认证，拉起浏览器: $URL"
    am start --user 0 -a android.intent.action.VIEW -d "$URL" >/dev/null 2>&1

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
        log "自动登录成功 (IP=$IP)，返回原界面"
        sleep 1
        input keyevent 4 >/dev/null 2>&1
    else
        log "12秒内未检测到联网，进入60秒冷却"
        COOLDOWN_UNTIL="$(( $(date +%s) + 60 ))"
    fi

    sleep 5
done

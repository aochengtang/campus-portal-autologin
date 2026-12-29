#!/system/bin/sh
# Campus Portal AutoLogin v1.3.0 - KernelSU / Magisk / APatch 后台守护脚本
# 核心机制：认证探活与拉起浏览器期间，通过策略路由 (ip rule) 将探测与认证流量强制绑定到 wlan0，
# 彻底解决“开着 5G 移动数据回宿舍连 Wi-Fi 时探活走了 5G 导致误判已联网/浏览器走 5G 打不开认证页”的问题。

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
RULE_PRIO="9090"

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

clean_wlan_rules() {
    while ip rule del priority "$RULE_PRIO" 2>/dev/null; do :; done
}

# 启动时先清理可能残留的临时策略路由
clean_wlan_rules
trap 'clean_wlan_rules; exit 0' INT TERM EXIT

echo "=== campus_portal_autologin v1.3.0 started $(date) ===" > "$LOG"

get_wlan_ip() {
    ip -4 addr show wlan0 2>/dev/null | sed -n 's/.*inet \([0-9.]*\)\/.*/\1/p' | head -n 1
}

get_wlan_table() {
    tbl="$(awk '$2=="wlan0"{print $1; exit}' /data/misc/net/rt_tables 2>/dev/null)"
    if [ -z "$tbl" ] && ip route show table wlan0 >/dev/null 2>&1; then
        tbl="wlan0"
    fi
    printf '%s' "$tbl"
}

get_wlan_agent_line() {
    dumpsys connectivity 2>/dev/null | grep "ni{WIFI CONNECTED" | grep "InterfaceName: wlan0 " | head -n 1
}

get_wlan_dns() {
    get_wlan_agent_line |
        sed -n 's/.*DnsAddresses: \[\([^]]*\)\].*/\1/p' |
        grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+' |
        head -n 1
}

is_wlan_marked_captive() {
    get_wlan_agent_line | grep -q "CAPTIVE_PORTAL"
}

extract_host() {
    printf '%s' "$1" | sed -n 's#^[a-zA-Z]*://\([^/:?]*\).*#\1#p'
}

resolve_ipv4() {
    host="$1"
    dns="$2"
    [ -z "$host" ] && return 0
    if printf '%s' "$host" | grep -qE '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'; then
        printf '%s\n' "$host"
        return 0
    fi
    if [ -n "$BB" ]; then
        if [ -n "$dns" ]; then
            out="$("$BB" nslookup "$host" "$dns" 2>/dev/null)"
        else
            out="$("$BB" nslookup "$host" 2>/dev/null)"
        fi
        printf '%s\n' "$out" | awk '/^Name:/{f=1; next} f && /^Address/{for(i=1;i<=NF;i++) if($i ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$/) print $i}'
    else
        ping -c 1 -W 2 "$host" 2>/dev/null | head -n 1 | grep -oE '[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+'
    fi
}

pin_ip_to_wlan() {
    target_ip="$1"
    tbl="$2"
    [ -n "$target_ip" ] && [ -n "$tbl" ] || return 0
    ip rule add to "${target_ip}/32" priority "$RULE_PRIO" table "$tbl" 2>/dev/null
}

pin_host_to_wlan() {
    host="$1"
    tbl="$2"
    dns="$3"
    [ -n "$host" ] && [ -n "$tbl" ] || return 1
    got=1
    for resolved_ip in $(resolve_ipv4 "$host" "$dns"); do
        pin_ip_to_wlan "$resolved_ip" "$tbl"
        got=0
    done
    return $got
}

# 将探活地址与认证页地址临时绑定到 wlan0 路由表，防止流量走 5G 移动数据或 VPN
setup_wlan_routes() {
    clean_wlan_rules
    TBL="$(get_wlan_table)"
    [ -n "$TBL" ] || return 1

    WLAN_DNS="$(get_wlan_dns)"
    [ -n "$WLAN_DNS" ] && pin_ip_to_wlan "$WLAN_DNS" "$TBL"

    PROBE_HOST="$(extract_host "$PROBE_URL")"
    pin_host_to_wlan "$PROBE_HOST" "$TBL" "$WLAN_DNS" || return 1

    PORTAL_HOST="$(extract_host "$1")"
    if [ -n "$PORTAL_HOST" ] && [ "$PORTAL_HOST" != "$PROBE_HOST" ]; then
        pin_host_to_wlan "$PORTAL_HOST" "$TBL" "$WLAN_DNS"
    fi
    return 0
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

get_top_pkg() {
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

http_get_wlan() {
    if command -v curl >/dev/null 2>&1; then
        curl --interface wlan0 --noproxy '*' -s --max-time 4 "$1" 2>/dev/null
    elif [ -n "$BB" ]; then
        "$BB" wget -q -T 4 -O - "$1" 2>/dev/null
    else
        return 1
    fi
}

# 调用前需已执行 setup_wlan_routes，确保 wget 走 wlan0 而非 5G
check_wlan_http_online() {
    res="$(http_get_wlan "$PROBE_URL")"
    [ "$res" = "Microsoft Connect Test" ]
}

# 检测网关重定向（同时提取跳转后的真实认证服务器 IP 并绑定到 wlan0）
detect_portal_and_pin() {
    TBL="$(get_wlan_table)"
    WLAN_DNS="$(get_wlan_dns)"
    if [ -n "$BB" ]; then
        out="$("$BB" wget -S --spider -T 4 "$PROBE_URL" 2>&1)"
        if ! printf '%s\n' "$out" | grep -q "HTTP/"; then
            # 某些网关对 --spider (HEAD) 不响应，回退用普通 GET 试探一次
            body="$("$BB" wget -q -T 4 -O - "$PROBE_URL" 2>/dev/null | head -c 256)"
            [ -n "$body" ] || return 1
        fi
        redir="$(printf '%s\n' "$out" | sed -n 's/^[[:space:]]*[Ll]ocation:[[:space:]]*\(https*:\/\/[^[:space:]]*\).*/\1/p' | head -n 1 | tr -d '\r')"
        if [ -n "$redir" ]; then
            rhost="$(extract_host "$redir")"
            [ -n "$rhost" ] && [ -n "$TBL" ] && pin_host_to_wlan "$rhost" "$TBL" "$WLAN_DNS"
            REDIR_DETECTED="$redir"
        fi
        return 0
    elif command -v curl >/dev/null 2>&1; then
        code="$(curl --interface wlan0 --noproxy '*' -s -o /dev/null -w '%{http_code}' --max-time 4 "$PROBE_URL" 2>/dev/null)"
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

    # 未连接 Wi-Fi：清理临时路由并低频休眠 15s
    if [ -z "$IP" ]; then
        clean_wlan_rules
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
                clean_wlan_rules
                LAST_OK_IP=""
                LAST_OK_TS=0
                sleep 15
                continue
                ;;
        esac
    fi

    NOW="$(date +%s)"
    TARGET_URL="$(printf '%s' "$PORTAL_URL" | sed "s/{IP}/$IP/g")"

    # 已联网状态：低频休眠 30s；每 RECHECK_SEC 强制走 wlan0 探活一次防止会话过期
    if [ "$IP" = "$LAST_OK_IP" ]; then
        if [ "$(( NOW - LAST_OK_TS ))" -lt "$RECHECK_SEC" ]; then
            sleep 30
            continue
        fi
        if is_wlan_marked_captive; then
            log "系统检测到 wlan0 处于需要认证状态 (IP=$IP)，准备重新认证"
            LAST_OK_IP=""
            LAST_OK_TS=0
        elif setup_wlan_routes "$TARGET_URL"; then
            if check_wlan_http_online; then
                clean_wlan_rules
                LAST_OK_TS="$NOW"
                sleep 30
                continue
            else
                clean_wlan_rules
                log "wlan0 探活发现校园网会话过期 (IP=$IP)，准备重新认证"
                LAST_OK_IP=""
                LAST_OK_TS=0
            fi
        else
            clean_wlan_rules
            sleep 10
            continue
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

    # 给刚连上的 wlan0 2 秒等待 netd 建立 wlan0 路由表
    sleep 2

    if ! setup_wlan_routes "$TARGET_URL"; then
        # wlan0 路由表尚未就绪，绝不走 5G 误探活，等下一轮
        clean_wlan_rules
        sleep 3
        continue
    fi

    # 若系统未标记 CAPTIVE_PORTAL 且强制走 wlan0 探活返回成功，说明确实已认证
    if ! is_wlan_marked_captive && check_wlan_http_online; then
        clean_wlan_rules
        LAST_OK_IP="$IP"
        LAST_OK_TS="$(date +%s)"
        log "wlan0 已联网 (IP=$IP)"
        sleep 30
        continue
    fi

    REDIR_DETECTED=""
    if ! is_wlan_marked_captive && ! detect_portal_and_pin; then
        clean_wlan_rules
        log "wlan0 无认证网关响应，跳过弹窗 (IP=$IP)"
        COOLDOWN_UNTIL="$(( $(date +%s) + COOLDOWN_SEC ))"
        sleep 10
        continue
    fi

    # 若系统已标记 CAPTIVE_PORTAL，也尝试抓一次跳转地址以将其 IP 绑定到 wlan0（保证开 5G 时浏览器也走 wlan0）
    if [ -z "$REDIR_DETECTED" ]; then
        detect_portal_and_pin >/dev/null 2>&1 || true
    fi
    if [ "$PORTAL_URL" = "http://www.msftconnecttest.com/redirect" ] && [ -n "$REDIR_DETECTED" ]; then
        TARGET_URL="$REDIR_DETECTED"
    fi

    BEFORE_PKG="$(get_top_pkg)"
    log "wlan0 未认证，已绑定策略路由并拉起浏览器 (原前台=$BEFORE_PKG): $TARGET_URL"
    am start --user 0 -a android.intent.action.VIEW -d "$TARGET_URL" >/dev/null 2>&1

    sleep 1
    LAUNCHED_PKG="$(get_top_pkg)"

    OK=0
    for i in 1 2 3 4 5 6; do
        sleep 2
        if check_wlan_http_online; then
            OK=1
            break
        fi
    done

    clean_wlan_rules

    if [ "$OK" = "1" ]; then
        LAST_OK_IP="$IP"
        LAST_OK_TS="$(date +%s)"
        if [ "$AUTO_BACK" = "1" ] && [ -n "$LAUNCHED_PKG" ] && [ "$BEFORE_PKG" != "$LAUNCHED_PKG" ]; then
            CURRENT_PKG="$(get_top_pkg)"
            if [ "$CURRENT_PKG" = "$LAUNCHED_PKG" ]; then
                log "wlan0 自动登录成功 (IP=$IP)，浏览器仍在前台，返回原界面"
                input keyevent 4 >/dev/null 2>&1
            else
                log "wlan0 自动登录成功 (IP=$IP)，用户已切换至 $CURRENT_PKG，不执行返回"
            fi
        else
            log "wlan0 自动登录成功 (IP=$IP)，跳过自动返回 (原前台=$BEFORE_PKG)"
        fi
    else
        log "12秒内未检测到 wlan0 联网，进入${COOLDOWN_SEC}秒冷却"
        COOLDOWN_UNTIL="$(( $(date +%s) + COOLDOWN_SEC ))"
    fi

    sleep 10
done

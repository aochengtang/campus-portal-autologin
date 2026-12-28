#!/system/bin/sh
ui_print "- Installing Campus Portal AutoLogin v1.2.0"
set_perm "$MODPATH/service.sh" 0 0 0755
ui_print "- 默认零配置开箱即用（支持会话过期自动复查 + 低功耗轮询）"
ui_print "- 可选外置配置: /data/adb/campus_autologin.conf"
ui_print "- 运行日志: /data/local/tmp/campus_autologin.log"
ui_print "- 安装完成，请重启手机生效"

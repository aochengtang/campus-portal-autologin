#!/system/bin/sh
ui_print "- Installing Campus Portal AutoLogin v1.3.0"
set_perm "$MODPATH/service.sh" 0 0 0755
ui_print "- 默认零配置开箱即用（已修复 5G/移动数据共存时不触发的问题）"
ui_print "- 可选外置配置: /data/adb/campus_autologin.conf"
ui_print "- 运行日志: /data/local/tmp/campus_autologin.log"
ui_print "- 安装完成，请重启手机生效"

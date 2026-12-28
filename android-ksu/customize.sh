#!/system/bin/sh
ui_print "- Installing Campus Portal AutoLogin v1.1.0"
set_perm "$MODPATH/service.sh" 0 0 0755
ui_print "- 默认开箱即用，无需手动修改模块"
ui_print "- 可选自定义配置: /data/adb/campus_autologin.conf"
ui_print "- 运行日志: /data/local/tmp/campus_autologin.log"
ui_print "- 安装完成，请重启手机生效"

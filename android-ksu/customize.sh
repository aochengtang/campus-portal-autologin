#!/system/bin/sh
ui_print "- Installing Campus Portal AutoLogin module"
set_perm "$MODPATH/service.sh" 0 0 0755
ui_print "- Done! Reboot to take effect."
ui_print "- Log: /data/local/tmp/campus_autologin.log"

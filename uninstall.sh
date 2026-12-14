#!/system/bin/sh
# PowerKeeper ONLY bind-mount module - cleanup on uninstall
DST="/system_ext/app/PowerKeeper/PowerKeeper.apk"

umount "$DST" 2>/dev/null

ZY=$(pidof zygote64 2>/dev/null)
[ -n "$ZY" ] && nsenter -t "$ZY" -m -- umount "$DST" 2>/dev/null

am force-stop com.miui.powerkeeper 2>/dev/null

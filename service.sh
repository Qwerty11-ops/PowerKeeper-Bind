#!/system/bin/sh
# PowerKeeper bind-mount module - late boot
# Does NOT use magic mount. Re-applies bind mount on every boot / soft-reboot.
# Patched APK is auto-copied from Kashi's FPS Limitation Patcher module.
# NOTE: KernelSU strips binds from zygote ns after boot -> watchdog.sh keeps re-applying.

MODDIR="${0%/*}"
LOG="$MODDIR/powerkeeper_bind.log"
DST="/system_ext/app/PowerKeeper/PowerKeeper.apk"
WATCHDOG="$MODDIR/watchdog.sh"

echo "powerkeeper_bind service $(date)" >> "$LOG" 2>/dev/null

# --- Find patched PowerKeeper.apk from Kashi's module ---
KASHI_APK=""
for kdir in /data/adb/modules/remove_fps_limits_69fps /data/adb/modules/remove_fps_limits_69fps*; do
  [ -d "$kdir" ] || continue
  for apk in "$kdir/system_ext/app/PowerKeeper/PowerKeeper.apk" "$kdir/system/app/PowerKeeper/PowerKeeper.apk"; do
    if [ -f "$apk" ]; then
      KASHI_APK="$apk"
      break 2
    fi
  done
done

if [ -z "$KASHI_APK" ]; then
  echo "service: Kashi's patched PowerKeeper.apk not found. Install Kashi's module first." >> "$LOG"
  exit 0
fi

SRC="$MODDIR/PowerKeeper.apk"

# Copy patched APK into our module if missing or outdated
KASHI_HASH=$(md5sum "$KASHI_APK" 2>/dev/null | cut -d' ' -f1)
SRC_HASH=$(md5sum "$SRC" 2>/dev/null | cut -d' ' -f1)
if [ "$KASHI_HASH" != "$SRC_HASH" ]; then
  cp "$KASHI_APK" "$SRC" 2>>"$LOG"
  echo "service: copied patched APK from Kashi's module ($KASHI_APK)" >> "$LOG"
fi

[ -f "$SRC" ] || { echo "SRC missing: $SRC" >> "$LOG"; exit 0; }
[ -f "$DST" ] || { echo "DST missing: $DST" >> "$LOG"; exit 0; }

# Wait for zygote64 (needed for nsenter bind)
i=0
while [ $i -lt 30 ]; do
  ZY=$(pidof zygote64 2>/dev/null)
  [ -n "$ZY" ] && break
  sleep 2
  i=$((i+1))
done

# 1) Bind in current (init/service) namespace
mount --bind "$SRC" "$DST" >> "$LOG" 2>&1
echo "bind main exit=$? src_hash=$(md5sum "$SRC" 2>/dev/null | cut -d' ' -f1)" >> "$LOG"

# 2) Bind into zygote64 namespace so newly forked apps see patched file
if [ -n "$ZY" ]; then
  nsenter -t "$ZY" -m -- mount --bind "$SRC" "$DST" >> "$LOG" 2>&1
  echo "bind zygote64($ZY) exit=$?" >> "$LOG"
  echo "zygote hash: $(md5sum /proc/$ZY/root$DST 2>/dev/null)" >> "$LOG"
fi

# 3) Remove /system_ext/app from ksud umount list if present (prevents ksud stripping the bind)
KSUD=""
[ -x /data/adb/ksud ] && KSUD=/data/adb/ksud
if [ -n "$KSUD" ]; then
  "$KSUD" umount list 2>/dev/null | grep -q "^/system_ext/app" && {
    "$KSUD" umount remove /system_ext/app >> "$LOG" 2>&1
    "$KSUD" umount save >> "$LOG" 2>&1
    echo "removed /system_ext/app from umount list" >> "$LOG"
  }
fi

# 4) Restart PowerKeeper so it forks from zygote with patched view
am force-stop com.miui.powerkeeper 2>/dev/null
sleep 1
monkey -p com.miui.powerkeeper -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1

# 5) Launch watchdog detached so it survives service.sh exit and keeps re-applying the bind
if [ -f "$WATCHDOG" ]; then
  chmod 755 "$WATCHDOG" 2>/dev/null
  setsid sh "$WATCHDOG" >/dev/null 2>&1 &
  echo "watchdog launched pid=$! $(date)" >> "$LOG"
fi

echo "done $(date)" >> "$LOG"

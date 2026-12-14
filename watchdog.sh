#!/system/bin/sh
# PowerKeeper bind watchdog
# KernelSU strips bind mounts from zygote's namespace shortly after boot
# (post-boot umount cleanup). PowerKeeper forks from zygote, so it then
# inherits the STOCK apk even though init/system_server still see patched.
# This loop re-applies the bind whenever main / zygote / PowerKeeper lose it.
# Auto-copies patched PowerKeeper.apk from Kashi's module if missing.

MODDIR="${0%/*}"
LOG="$MODDIR/powerkeeper_bind.log"
DST="/system_ext/app/PowerKeeper/PowerKeeper.apk"
PIDFILE="$MODDIR/watchdog.pid"
PKG="com.miui.powerkeeper"

# Singleton: don't run two watchdogs
if [ -f "$PIDFILE" ]; then
  OLD=$(cat "$PIDFILE" 2>/dev/null)
  if [ -n "$OLD" ] && kill -0 "$OLD" 2>/dev/null; then
    exit 0
  fi
fi
echo $$ > "$PIDFILE"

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
  echo "watchdog: Kashi's patched PowerKeeper.apk not found. Install Kashi's module first." >> "$LOG"
  exit 0
fi

SRC="$MODDIR/PowerKeeper.apk"

# Copy patched APK into our module if missing or outdated
KASHI_HASH=$(md5sum "$KASHI_APK" 2>/dev/null | cut -d' ' -f1)
SRC_HASH=$(md5sum "$SRC" 2>/dev/null | cut -d' ' -f1)
if [ "$KASHI_HASH" != "$SRC_HASH" ]; then
  cp "$KASHI_APK" "$SRC" 2>>"$LOG"
  echo "watchdog: copied patched APK from Kashi's module ($KASHI_APK)" >> "$LOG"
fi

[ -f "$SRC" ] || { echo "watchdog: SRC missing $SRC" >> "$LOG"; exit 0; }
SRC_HASH=$(md5sum "$SRC" 2>/dev/null | cut -d' ' -f1)
[ -n "$SRC_HASH" ] || { echo "watchdog: cannot hash SRC" >> "$LOG"; exit 0; }
echo "watchdog started pid=$$ src_hash=$SRC_HASH $(date)" >> "$LOG"

hash_of() {
  # $1 = path to read through (respects target process mount ns via /proc/PID/root)
  md5sum "$1" 2>/dev/null | cut -d' ' -f1
}

while true; do
  # 1) Main (init/service) namespace
  CUR=$(hash_of "$DST")
  if [ "$CUR" != "$SRC_HASH" ]; then
    mount --bind "$SRC" "$DST" 2>>"$LOG"
    echo "watchdog: main ns rebind exit=$? was=$CUR $(date)" >> "$LOG"
  fi

  # 2) Zygote namespace (future apps fork from here)
  ZY=$(pidof zygote64 2>/dev/null)
  if [ -n "$ZY" ]; then
    CUR=$(hash_of "/proc/$ZY/root$DST")
    if [ "$CUR" != "$SRC_HASH" ]; then
      nsenter -t "$ZY" -m -- mount --bind "$SRC" "$DST" 2>>"$LOG"
      echo "watchdog: zygote64($ZY) rebind exit=$? was=$CUR $(date)" >> "$LOG"
    fi
  fi

  # 3) PowerKeeper namespace (already-running instance)
  PK=$(pidof $PKG 2>/dev/null)
  if [ -n "$PK" ]; then
    CUR=$(hash_of "/proc/$PK/root$DST")
    if [ "$CUR" != "$SRC_HASH" ]; then
      nsenter -t "$PK" -m -- mount --bind "$SRC" "$DST" 2>>"$LOG"
      echo "watchdog: powerkeeper($PK) rebind exit=$? was=$CUR $(date)" >> "$LOG"
      # Verify; if direct bind didn't take, restart it so it reforks from patched zygote
      sleep 1
      CUR2=$(hash_of "/proc/$PK/root$DST")
      if [ "$CUR2" != "$SRC_HASH" ]; then
        echo "watchdog: powerkeeper still stock after bind, force-stopping $(date)" >> "$LOG"
        am force-stop $PKG 2>/dev/null
        sleep 2
        monkey -p $PKG -c android.intent.category.LAUNCHER 1 >/dev/null 2>&1
      fi
    fi
  fi

  sleep 15
done

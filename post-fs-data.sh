#!/system/bin/sh
# PowerKeeper bind-mount module - early boot
# Auto-copies patched PowerKeeper.apk from Kashi's FPS Limitation Patcher module if missing.
# Bind as early as possible so system_server / early apps inherit patched view.
# service.sh re-does it later (incl. zygote64 nsenter) as a safety net.

MODDIR="${0%/*}"
LOG="$MODDIR/powerkeeper_bind.log"
DST="/system_ext/app/PowerKeeper/PowerKeeper.apk"

echo "powerkeeper_bind post-fs-data $(date)" >> "$LOG" 2>/dev/null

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
  echo "post-fs-data: Kashi's patched PowerKeeper.apk not found. Install Kashi's module first." >> "$LOG"
  exit 0
fi

SRC="$MODDIR/PowerKeeper.apk"

# Copy patched APK into our module if missing or outdated
KASHI_HASH=$(md5sum "$KASHI_APK" 2>/dev/null | cut -d' ' -f1)
SRC_HASH=$(md5sum "$SRC" 2>/dev/null | cut -d' ' -f1)
if [ "$KASHI_HASH" != "$SRC_HASH" ]; then
  cp "$KASHI_APK" "$SRC" 2>>"$LOG"
  echo "post-fs-data: copied patched APK from Kashi's module ($KASHI_APK)" >> "$LOG"
fi

[ -f "$SRC" ] || { echo "SRC missing: $SRC" >> "$LOG"; exit 0; }
[ -f "$DST" ] || { echo "DST missing: $DST" >> "$LOG"; exit 0; }

mount --bind "$SRC" "$DST" >> "$LOG" 2>&1
echo "post-fs-data bind exit=$?" >> "$LOG"

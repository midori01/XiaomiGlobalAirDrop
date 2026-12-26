#!/system/bin/sh
MODDIR=${0%/*}
PKG=com.google.android.mosey
SVC=com.google.android.moseyservice.IMoseyService/default

yesno() { if "$@" >/dev/null 2>&1; then echo yes; else echo NO; fi; }
has() { printf '%s\n' "$dump" | grep -q "$1"; }

STATE_DIR=/metadata/xiaomi_global_airdrop
# Not while a patched boot is still starting up: its marker must survive.
if [ "$(cat /sys/module/firmware_class/parameters/path)" != "/data/adb/modules/xiaomi_global_airdrop/firmware" ] &&
   [ -f "$STATE_DIR/failed" ]; then
    rm -f "$STATE_DIR/failed" "$STATE_DIR/pending"
    echo "Patched Wi-Fi is enabled again: reboot to retry."
fi
echo "Status: $(cat "$MODDIR/status" 2>/dev/null || echo 'not started yet')"
mounted() { [ -f /system_ext/framework/com.google.android.moseylib.jar ] && [ -d /product/priv-app/MoseyApp ]; }
echo "Module files mounted: $(yesno mounted) (needs a metamodule)"
dump=$(dumpsys package "$PKG" 2>/dev/null)
echo "Quick Share Extension: $(pm path "$PKG" 2>/dev/null | head -1 | cut -d: -f2)"
echo "  privileged: $(yesno has 'privateFlags=.*PRIVILEGED')"
for p in MANAGE_WIFI_INTERFACES BLUETOOTH_PRIVILEGED LOCATION_HARDWARE NEARBY_WIFI_DEVICES; do
    echo "  $p: $(yesno has "android.permission.$p: granted=true")"
done
# KernelSU runs this under busybox ash, whose ps lacks LABEL/NAME; use toybox ps.
label() { /system/bin/ps -A -o LABEL,NAME 2>/dev/null | awk -v p="$1" '$2 == p {print $1; exit}'; }
l=$(label "$PKG")
echo "  process: ${l:-not running (started on demand by Quick Share)}"
l=$(label mosey_server)
echo "mosey_server: ${l:-$(getprop init.svc.mosey_server) (lazy service, starts on demand)}"
if service check "$SVC" 2>/dev/null | grep -q ': found'; then
    echo "  service registered: yes"
elif [ -z "$l" ]; then
    echo "  service registered: no (normal while idle)"
else
    echo "  service registered: NO"
fi
# GMS only binds Mosey's ExternalSharingService when both nearby flags are forced, so a live
# binding proves them. The hook's own log lines are gone from logcat within a minute of boot.
G=/data/adb/modules/gmstweaks
if [ -d "$G" ] && [ ! -e "$G/disable" ] && [ ! -e "$G/remove" ]; then
    hook="GMS Tweaks"
    n=$(logcat -d -s QSUZygisk 2>/dev/null | grep -E 'Flag (45802344|45704091) hook active' | grep -o -E '4580234[4]|4570409[1]' | sort -u | wc -l)
else
    hook="bundled hook"
    n=$(logcat -d -s XGAirDrop 2>/dev/null | grep 'forced true' | grep -o -E '4580234[4]|4570409[1]' | sort -u | wc -l)
fi
if dumpsys activity services "$PKG" 2>/dev/null | grep -q -E "binding=AppBindRecord\{.* $PKG/\.ExternalSharingService(Lite)?:com\.google\.android\.gms\}"; then
    echo "GMS flags ($hook): active (GMS is bound to Quick Share Extension)"
elif [ "$n" -gt 0 ]; then
    echo "GMS flags ($hook): $n of 2 forced (seen in logcat); GMS not bound to Quick Share Extension right now"
else
    echo "GMS flags ($hook): unknown; GMS not bound to Quick Share Extension right now (open Quick Share and rerun)"
fi
echo "Wi-Fi firmware: $(cat /sys/kernel/peach_v2/wlan/fw/[0-9]*/version 2>/dev/null | head -1)"
echo "Wonder: loaded=$(yesno test -d /sys/module/wonder) enable=$(cat /proc/sys/net/wonder/wonder_enable 2>/dev/null)"
echo "  wiphys: $(ls /sys/class/ieee80211 2>/dev/null | tr '\n' ' ')"
echo "  ifaces: $(ls /sys/class/net 2>/dev/null | grep -E 'wonder|mosey' | tr '\n' ' ')"

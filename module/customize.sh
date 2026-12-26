#!/system/bin/sh
SUPPORTED_DEVICES="popsicle pandora nezha myron pudding"
KERNEL_BASE=6.12.69
STATE_DIR=/metadata/xiaomi_global_airdrop

KSUD=/data/adb/ksu/bin/ksud
MIDORISU_ONLY='! This module is for MidoriSU only; other KernelSU managers are not supported.'
[ "$KSU" = true ] && [ -x "$KSUD" ] || abort "$MIDORISU_ONLY"
[ "$("$KSUD" --help 2>/dev/null | head -1)" = 'MidoriSU userspace cli' ] || abort "$MIDORISU_ONLY"
preinit=$("$KSUD" module preinit status 2>&1) || abort "$MIDORISU_ONLY"
case "$(printf '%s\n' "$preinit" | head -1)" in
    *disabled*) abort '! Module preinit is disabled after failed boots; run `ksud module preinit reset` first.' ;;
esac
if printf '%s\n' "$preinit" | awk '$2 == "unsupported" {found = 1} END {exit !found}'; then
    abort '! Module preinit is unavailable on this kernel (late-load mode or preinit=0).'
fi
[ "$ARCH" = arm64 ] || abort '! arm64 only'
[ "$API" -ge 36 ] || abort '! Android 16 or newer is required'

device=$(getprop ro.product.device)
case " $SUPPORTED_DEVICES " in *" $device "*) ;; *) abort "! Unsupported device: $device" ;; esac
case "$(uname -r)" in "$KERNEL_BASE"|"$KERNEL_BASE"[!0-9]*) ;; *) abort "! Kernel $KERNEL_BASE is required" ;; esac
[ -f /vendor_dlkm/lib/modules/qca_cld3_peach_v2.ko ] || abort '! Peach v2 Wi-Fi driver not found'
for f in /system_ext/bin/mosey_server /system_ext/lib64/libmosey_daemon_ffi.so /system_ext/etc/init/mosey.rc; do
    [ -f "$f" ] || abort "! ROM lacks $f (Quick Share Extension native service)"
done
# GMS only binds Quick Share Extension when nearby flags 45802344 and 45704091 are true.
# The bundled Zygisk hook forces them unless GMS Tweaks is active, which must then do it.
if [ ! -d /data/adb/modules/zygisksu ] ||
    [ -e /data/adb/modules/zygisksu/disable ] || [ -e /data/adb/modules/zygisksu/remove ]; then
    ui_print '! Zygisk Next is not installed or not enabled: AirDrop devices will not show up'
fi
GMSTWEAKS=/data/adb/modules/gmstweaks
gmstweaks=$(sed -n 's/^versionCode=//p' $GMSTWEAKS/module.prop 2>/dev/null)
if [ -n "$gmstweaks" ] && [ "$gmstweaks" -lt 221 ] && [ ! -e $GMSTWEAKS/disable ] && [ ! -e $GMSTWEAKS/remove ]; then
    ui_print '! GMS Tweaks older than v2.2.1 is installed: update it, or AirDrop stays hidden'
fi

# KernelSU mounts module files only through a metamodule.
META=/data/adb/metamodule
if [ ! -d "$META" ] || [ -e "$META/disable" ] || [ -e "$META/remove" ]; then
    abort '! No active metamodule: install one (NoMount, for example), reboot, then install this module again'
fi

for old in miairdrop_peach_fw miairdrop_xos quickshare_airdrop; do
    if [ -d "/data/adb/modules/$old" ] && [ ! -e "/data/adb/modules/$old/remove" ]; then
        abort "! Remove $old first: it drives the same Wi-Fi firmware and driver"
    fi
done

(cd "$MODPATH" && sha256sum -c -s SHA256SUMS) || abort '! Payload checksum mismatch'

# Quick Share Extension must be a privileged app. Use the copy this phone already has;
# Play keeps updating it in /data/app.
MOSEY=com.google.android.mosey
APP=$MODPATH/system/product/priv-app/MoseyApp
apks=$(pm path "$MOSEY" 2>/dev/null </dev/null | cut -d: -f2)
[ -n "$apks" ] || abort '! Install "Quick Share Extension" (com.google.android.mosey) from Google Play first'
pm list packages -d 2>/dev/null </dev/null | grep -qx "package:$MOSEY" &&
    abort '! Quick Share Extension is disabled: enable it in Settings first'
mkdir -p "$APP"
for apk in $apks; do
    cp "$apk" "$APP/" || abort "! Cannot copy $apk"
done
# PackageManager refuses to boot when a privileged app requests a platform permission of
# privileged level that is neither allowed nor denied here, so deny whatever this version
# adds. Read the names from the copied manifest's string pool (UTF-8 or UTF-16), which also
# holds the requests that depend on the Android version.
ALLOW=$MODPATH/system/product/etc/permissions/privapp-permissions-$MOSEY.xml
NAMES='(com\.)?android(\.[a-z0-9]+)*\.permission\.[A-Za-z0-9_]+'
: >"$TMPDIR/requested"
for apk in "$APP"/*.apk; do
    { unzip -p "$apk" AndroidManifest.xml >"$TMPDIR/manifest" &&
        tr '\0' '\n' <"$TMPDIR/manifest" >"$TMPDIR/utf8" &&
        tr '\0\n' '  ' <"$TMPDIR/manifest" >"$TMPDIR/spaced" &&
        sed 's/   */\n/g; s/ //g' "$TMPDIR/spaced" >"$TMPDIR/utf16"; } || abort "! Cannot read $apk"
    for f in utf8 utf16; do
        grep -aoE "$NAMES" "$TMPDIR/$f" >>"$TMPDIR/requested"
        rc=$?
        [ $rc -le 1 ] || abort "! Cannot read the permissions in $apk"
        [ $rc = 1 ] || break
    done
done
grep -qx android.permission.MANAGE_WIFI_INTERFACES "$TMPDIR/requested" ||
    abort '! Cannot read the permissions of Quick Share Extension'
while read -r perm; do
    grep -qF "\"$perm\"" "$ALLOW" ||
        sed -i "s|^    </privapp-permissions>|        <deny-permission name=\"$perm\" />\n&|" "$ALLOW"
    grep -qF "\"$perm\"" "$ALLOW" || abort "! Cannot add $perm to the permission list"
done <"$TMPDIR/requested"
tail -n 1 "$ALLOW" | grep -q '</permissions>' || abort '! The permission list is incomplete'
ui_print "- Using the installed Quick Share Extension ($(printf '%s\n' "$apks" | wc -l) APKs)"

# A fresh install retries the patched firmware even after failed boots.
rm -f "$STATE_DIR/failed" "$STATE_DIR/pending"

set_perm_recursive "$MODPATH" 0 0 0755 0644
for f in service.sh post-fs-data.sh action.sh uninstall.sh preinit/bin/fwsel; do
    set_perm "$MODPATH/$f" 0 0 0755
done
set_perm_recursive "$MODPATH/firmware" 0 0 0755 0644 u:object_r:firmware_file:s0
ui_print '- Reboot to activate. Open the module action for status.'

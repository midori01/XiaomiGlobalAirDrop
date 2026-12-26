#!/system/bin/sh
# Late boot: confirm the patched firmware, swap in the Wonder-capable driver, load Wonder,
# and grant Quick Share Extension its runtime permissions.
MODDIR=${0%/*}
STATE_DIR=/metadata/xiaomi_global_airdrop
FW_PARAM=/sys/module/firmware_class/parameters/path
FW_DIR=/data/adb/modules/xiaomi_global_airdrop/firmware
FW_EXPECTED='FW:2.0.0.1.46.17 HW:PEACH_V2'
DRIVER=qca_cld3_peach_v2
STOCK_DRIVER=/vendor_dlkm/lib/modules/$DRIVER.ko
INI=wlan/qca_cld/peach_v2/WCNSS_qcom_cfg.ini
MOSEY=com.google.android.mosey
LOG=$MODDIR/service.log

umask 022
exec >"$LOG" 2>&1
status() {
    printf '%s\n' "$*" >"$MODDIR/status.new" && mv "$MODDIR/status.new" "$MODDIR/status"
    echo "$(cut -d' ' -f1 /proc/uptime) $*"
}
settle() { sleep "${1:-1}"; }
wait_for() {
    # wait_for <tries> <command...>: poll once a second
    n=$1; shift
    while [ "$n" -gt 0 ]; do
        "$@" && return 0
        n=$((n - 1)); settle
    done
    return 1
}
# Android shell commands hand their stdio to system_server over binder, which cannot
# use this script's log file; give them /dev/null and pipes instead.
android() { "$@" </dev/null 2>&1 | cat; }
setting() { android settings get global "$1"; }
# Unset until the user first touches the switch.
scan_setting() { setting wifi_scan_always_enabled | sed 's/^null$/0/'; }
live_firmware() { cat /sys/kernel/peach_v2/wlan/fw/[0-9]*/version 2>/dev/null | head -1; }
# The version line continues with board details, so compare only its first two fields.
firmware_live() { [ "$(live_firmware | cut -d' ' -f1-2)" = "$FW_EXPECTED" ]; }
wlan_up() {
    flags=$(cat /sys/class/net/wlan0/flags 2>/dev/null)
    [ -n "$flags" ] && [ $((flags & 1)) = 1 ]
}
driver_live() { [ "$(cat /sys/module/$DRIVER/initstate 2>/dev/null)" = live ]; }
driver_idle() { [ "$(cat /sys/module/$DRIVER/refcnt 2>/dev/null)" = 0 ]; }
boot_done() { [ "$(getprop sys.boot_completed)" = 1 ]; }
# Empty: never started this boot.
service_stopped() { case $(getprop "init.svc.$1") in ''|stopped) ;; *) return 1 ;; esac; }
wonder_ready() { [ -r /proc/sys/net/wonder/wonder_enable ]; }
# The Wi-Fi switches as the user left them. PREFS outlives a crash in the middle of the swap.
PREFS=$STATE_DIR/prefs
# wifi_on: 1 on, 2 on in airplane mode, 0 and 3 off.
valid_prefs() { case "$wifi:$scan" in [0-3]:[01]) ;; *) return 1 ;; esac; }
read_prefs() {
    if [ -f "$PREFS" ]; then
        saved=$(cat "$PREFS") || return 1
        wifi=${saved% *} scan=${saved#* }
        valid_prefs && return 0
        rm -f "$PREFS"
    fi
    wifi=$(setting wifi_on)
    scan=$(scan_setting)
    valid_prefs
}
# Call before the first change to a switch; keeps what an earlier call or boot saved.
remember_prefs() { wait_for 30 read_prefs && save_prefs; }
save_prefs() { echo "$wifi $scan" >"$PREFS.new" && sync && mv "$PREFS.new" "$PREFS" && sync; }
wifi_on() { [ "$1" = 1 ] || [ "$1" = 2 ]; }
prefs_restored() {
    [ "$(scan_setting)" = "$scan" ] || return 1
    now=$(setting wifi_on)
    case $now in [0-3]) ;; *) return 1 ;; esac
    if wifi_on "$wifi"; then wifi_on "$now"; else ! wifi_on "$now"; fi
}
restore_prefs() {
    if [ "$scan" = 1 ]; then
        android cmd wifi set-scan-always-available enabled
    else
        android cmd wifi set-scan-always-available disabled
    fi
    if wifi_on "$wifi"; then
        android cmd wifi set-wifi-enabled enabled
    else
        android cmd wifi set-wifi-enabled disabled
    fi
    wait_for 10 prefs_restored
}
# Android writes the switches to storage up to 10 seconds later. Without this call the next
# boot restores them again.
forget_prefs() { settle 12; sync; rm -f "$PREFS"; sync; }
stop_wifi() {
    android cmd wifi set-scan-always-available disabled
    android cmd wifi set-wifi-enabled disabled
    stop wpa_supplicant
    stop vendor.wifi_hal_legacy
    wait_for 25 service_stopped wpa_supplicant &&
        wait_for 25 service_stopped vendor.wifi_hal_legacy &&
        wait_for 10 driver_idle
}
start_services() {
    [ "$hal" = running ] && start vendor.wifi_hal_legacy
    [ "$wpa" = running ] && start wpa_supplicant
}
fail() {
    rm -rf "$FW_DIR/wlan"
    # The pending marker stays, so this boot counts as a failed try (see preinit/fwsel.c).
    status "Failed: $*. After two failed boots stock Wi-Fi stays in use."
    [ -f "$PREFS" ] && valid_prefs && restore_prefs && forget_prefs
    exit 1
}
# Put the stock driver back so this boot still has Wi-Fi.
fail_stock() {
    stop_wifi
    [ -d /sys/module/wonder ] && rmmod wonder
    [ -d "/sys/module/$DRIVER" ] && wait_for 5 rmmod "$DRIVER"
    rm -rf "$FW_DIR/wlan"
    # Let the stock driver load the stock firmware. An empty write never reaches the parameter.
    echo >"$FW_PARAM"
    insmod "$STOCK_DRIVER" && wait_for 30 test -d /sys/class/net/wlan0 ||
        echo 'the stock Wi-Fi driver did not start; reboot to get Wi-Fi back'
    start_services
    fail "$@"
}

status 'Starting...'
# The first boot after a system update takes long.
wait_for 1800 boot_done || exit 0

for p in BLUETOOTH_SCAN BLUETOOTH_ADVERTISE BLUETOOTH_CONNECT NEARBY_WIFI_DEVICES \
         ACCESS_FINE_LOCATION ACCESS_COARSE_LOCATION ACCESS_BACKGROUND_LOCATION \
         ACCESS_MEDIA_LOCATION ACCESS_LOCAL_NETWORK READ_MEDIA_VISUAL_USER_SELECTED; do
    android pm grant "$MOSEY" "android.permission.$p" >/dev/null
done

# An earlier boot ended in the middle of the swap: give the user their switches back.
[ -f "$PREFS" ] && read_prefs && restore_prefs && forget_prefs

if [ -f "$STATE_DIR/failed" ]; then
    status 'Stock Wi-Fi: patched Wi-Fi failed to start twice. Run the module action to retry.'
    exit 0
fi
case "$(uname -r)" in
    6.12.69|6.12.69[!0-9]*) ;;
    *)
        status 'Stock Wi-Fi: this module version only supports kernel 6.12.69.'
        exit 0
        ;;
esac
if [ "$(cat "$FW_PARAM")" != "$FW_DIR" ]; then
    status 'Stock Wi-Fi: patched firmware was not selected this boot (update MidoriSU if this stays).'
    exit 0
fi

# 1. The patched firmware must be running. Wi-Fi must be on once for the chip to boot.
if ! firmware_live && ! wifi_on "$(setting wifi_on)"; then
    remember_prefs || fail 'the Wi-Fi settings are unreadable or cannot be saved'
    android cmd wifi set-wifi-enabled enabled
fi
firmware_up=true
wait_for 120 firmware_live || firmware_up=false
remember_prefs || fail 'the Wi-Fi settings are unreadable or cannot be saved'
hal=$(getprop init.svc.vendor.wifi_hal_legacy)
wpa=$(getprop init.svc.wpa_supplicant)
if ! $firmware_up; then
    live=$(live_firmware)
    fail_stock "firmware '$live' is not $FW_EXPECTED"
fi
status 'Patched firmware is running; loading the Wonder driver...'

# 2. The provider delivers an A-MSDU that spans several RX buffers without its header, so
# use buffers that hold a whole MPDU. The firmware loader looks in FW_DIR first; the copy is
# rebuilt every boot to follow system updates.
rm -f "$FW_DIR/$INI"
mkdir -p "$FW_DIR/${INI%/*}"
if awk '/^dp_rx_buffer_size=/ {next} /^END/ && !n {print "dp_rx_buffer_size=4096"; n = 1} {print}
        END {if (!n) print "dp_rx_buffer_size=4096"}' "/vendor/firmware/$INI" >"$FW_DIR/$INI.new"; then
    mv "$FW_DIR/$INI.new" "$FW_DIR/$INI"
else
    rm -f "$FW_DIR/$INI.new"
    echo "cannot read /vendor/firmware/$INI; using it unchanged"
fi
chcon -R u:object_r:firmware_file:s0 "$FW_DIR/wlan"

# 3. Swap the stock driver for the Wonder provider build and load wonder.ko.
# A forced country code lives in the framework only; a fresh driver instance boots with its
# own default (e.g. the SIM's), so it has to be pushed again afterwards.
forced_cc=$(dumpsys wifi 2>/dev/null </dev/null | sed -n 's/^mOverrideCountryCode: //p' | head -1)
# A soft reboot runs this again with Wonder still loaded.
[ -d /sys/module/wonder ] && rmmod wonder
if ! stop_wifi; then
    start_services
    fail 'the Wi-Fi services did not stop'
fi
if ! rmmod "$DRIVER"; then
    start_services
    fail 'cannot unload the stock Wi-Fi driver'
fi
insmod "$MODDIR/kmod/$DRIVER.ko" || fail_stock 'the Wi-Fi driver does not match this system'
wait_for 10 driver_live || fail_stock 'the Wi-Fi driver did not start'
wait_for 30 test -d /sys/class/net/wlan0 || fail_stock 'wlan0 did not appear'
# The driver has read its INI; stock firmware boots must not find it.
rm -rf "$FW_DIR/wlan"
start_services
# Wonder needs the firmware services that the first interface start sets up.
android cmd wifi set-wifi-enabled enabled
wait_for 45 wlan_up || fail_stock 'wlan0 did not come up'
case "$forced_cc" in
    [A-Z0-9][A-Z0-9]) android cmd wifi force-country-code enabled "$forced_cc" ;;
esac
insmod "$MODDIR/kmod/wonder.ko" || fail_stock 'wonder.ko did not load'
wait_for 15 wonder_ready || fail_stock 'the Wonder sysctl did not appear'
echo 1 >/proc/sys/net/wonder/wonder_enable || fail_stock 'cannot enable Wonder'
restored=true
restore_prefs || restored=false

rm -f "$STATE_DIR/pending"
sync
sh "$MODDIR/dualwifi.sh" &
if [ ! -f /system_ext/framework/com.google.android.moseylib.jar ] || [ ! -d /product/priv-app/MoseyApp ]; then
    status 'Not working: the module files are not mounted. Install or enable a metamodule and reboot.'
    $restored && forget_prefs
elif $restored; then
    status 'Ready: Quick Share can reach AirDrop devices.'
    forget_prefs
else
    status 'Ready, but the Wi-Fi switches are not as before; the next boot restores them.'
fi

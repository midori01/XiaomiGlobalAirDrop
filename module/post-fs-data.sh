#!/system/bin/sh
MODDIR=${0%/*}
FW_DIR=$MODDIR/firmware
FW_PARAM=/sys/module/firmware_class/parameters/path

# service.sh rebuilds this for its driver; the stock driver must not see an old copy.
[ -L "$FW_DIR" ] || rm -rf "$FW_DIR/wlan"

# If preinit selected our firmware, make sure the files are intact and readable by
# the kernel loader; otherwise fall back to stock.
[ "$(cat "$FW_PARAM")" = "/data/adb/modules/xiaomi_global_airdrop/firmware" ] || exit 0
if [ -L "$FW_DIR" ] || [ -L "$FW_DIR/peach" ] ||
   ! (cd "$MODDIR" && sha256sum -c -s SHA256SUMS); then
    # Stock firmware for this boot; it stays unconfirmed, so fwsel counts it as failed.
    # An empty write never reaches the parameter, so write a newline.
    echo > "$FW_PARAM"
    exit 0
fi
chcon -R u:object_r:firmware_file:s0 "$FW_DIR"

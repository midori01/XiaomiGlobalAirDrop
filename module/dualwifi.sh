#!/system/bin/sh
# The second connection of Xiaomi's dual Wi-Fi shares the 5 GHz radio with Quick Share, which
# loses frames or even whole connections while the radio is on the other channel. Pause that
# connection while mosey0 exists. After a crash the framework brings it back with Wi-Fi.
MODDIR=${0%/*}
NET=/sys/class/net
mode() { CLASSPATH=$MODDIR/dualwifi.jar app_process / com.midori.xga.DualWifi "$@" </dev/null; }
# system_server cannot use the log file, so no command may hand it over (see service.sh).
switched_off() { [ "$(settings get system slave_wifi_on </dev/null 2>/dev/null)" = 0 ]; }

log() { echo "$(cut -d' ' -f1 /proc/uptime) $*"; }

# busybox ip cannot monitor. The first line covers a session that is already running.
while :; do echo mosey0; /system/bin/ip monitor link </dev/null; sleep 5; done | while read -r event; do
    case $event in *mosey0*) ;; *) continue ;; esac
    gone=0 hold=
    while :; do
        if [ -d "$NET/mosey0" ]; then
            gone=0
            # At the start the connection may still be coming up, and the framework brings it
            # back when Wi-Fi is turned on again.
            if [ -z "$hold" ] || { [ -d "$NET/wlan1" ] && [ $hold -le 0 ]; }; then
                old=$(mode 0)
                hold=5
                if [ "${old:-0}" != 0 ]; then
                    paused=$old
                    log "Dual Wi-Fi paused (mode $paused)"
                fi
            fi
            hold=$((hold - 1))
        elif [ -z "$paused" ] || [ $gone -ge 10 ]; then
            break
        else
            # Quick Share often stops a session only to start the next one, so wait 5 seconds.
            # If all tries fail, the mode is kept for the next session.
            gone=$((gone + 1))
            if [ $gone -gt 5 ]; then
                # The user may have turned the switch off in the meantime.
                if switched_off; then
                    paused=
                elif [ -n "$(mode "$paused")" ]; then
                    log 'Dual Wi-Fi resumed'
                    paused=
                fi
            fi
        fi
        sleep 1
    done
done

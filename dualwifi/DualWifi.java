package com.midori.xga;

import android.os.IBinder;

/**
 * Prints the framework's multi-internet mode, which keeps the second connection of Xiaomi's
 * dual Wi-Fi alive. Sets a new mode first when an argument is given, so no output means that
 * this failed. The user's switch is a separate setting and stays as it is. Runs as root through
 * app_process.
 */
public final class DualWifi {
    public static void main(String[] args) throws Exception {
        IBinder binder = (IBinder) Class.forName("android.os.ServiceManager")
                .getMethod("getService", String.class).invoke(null, "wifi");
        Object wifi = Class.forName("android.net.wifi.IWifiManager$Stub")
                .getMethod("asInterface", IBinder.class).invoke(null, binder);
        Class<?> api = Class.forName("android.net.wifi.IWifiManager");
        Object mode = api.getMethod("getStaConcurrencyForMultiInternetMode").invoke(wifi);
        if (args.length > 0 && !mode.toString().equals(args[0])
                && !(boolean) api.getMethod("setStaConcurrencyForMultiInternetMode", int.class)
                        .invoke(wifi, Integer.parseInt(args[0]))) {
            return;
        }
        System.out.println(mode);
    }
}

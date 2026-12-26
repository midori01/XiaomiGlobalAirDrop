# Quick Share AirDrop for Xiaomi Global

English | [简体中文](README_CN.md) | [日本語](README_JP.md) | [한국어](README_KR.md)

A MidoriSU module that lets Google Quick Share exchange files with Apple AirDrop on Xiaomi global ROMs. Tested only on Xiaomi 17 Ultra (`nezha`).

## Requirements

All are required. The installer checks for anything missing.

| What | Details |
|---|---|
| Phone | Xiaomi global ROM, Android 16+, kernel 6.12.69, Peach v2 Wi-Fi: `popsicle`, `pandora`, `nezha`, `myron`, `pudding` |
| ROM | Must ship `/system_ext/bin/mosey_server`, `/system_ext/lib64/libmosey_daemon_ffi.so`, and `/system_ext/etc/init/mosey.rc` |
| [MidoriSU](https://github.com/midori01/KernelSU) | Latest version; other KernelSU managers are rejected |
| **Metamodule** | Required: KernelSU does not mount module files itself, so a [metamodule](https://kernelsu.org/guide/metamodule.html) is needed. Tested with [NoMount](https://github.com/maxsteeel/nomount/releases); others that mount `/product` and `/system_ext` (such as [meta-overlayfs](https://github.com/KernelSU-Modules-Repo/meta-overlayfs)) are untested |
| [Zygisk Next](https://github.com/Dr-TSNG/ZygiskNext) | Enables AirDrop in Google Play services; missing it only warns during install, but Apple devices will not appear |
| Quick Share Extension | `com.google.android.mosey` from the Play Store (see step 2) |

## Install

Follow this order.

1. Install a metamodule and Zygisk Next in MidoriSU, then **reboot** (only one metamodule can be active).
2. Install Quick Share Extension: search may miss it, so tap [this link](https://play.google.com/store/apps/details?id=com.google.android.mosey) on the phone and open it with the Play Store (a browser shows an error). If unavailable there, use [APKMirror](https://www.apkmirror.com/apk/google-inc/quick-share-extension/); its split bundle needs the APKMirror Installer app.
3. Download `XiaomiGlobalAirDrop-v*.zip` (not *Source code*) from [Releases](https://github.com/midori01/XiaomiGlobalAirDrop/releases), install it in MidoriSU and **reboot**. Wi-Fi briefly disconnects once on every boot; this is normal.
4. About a minute after unlocking, run the module action in MidoriSU and confirm `Status: Ready`, `Module files mounted: yes`, and `privileged: yes`.

Update: install the new zip over the old one and reboot. Uninstall: remove the module and reboot; stock driver and firmware are never modified.

## Use

Turn on Wi-Fi and Bluetooth on both devices.

- **iPhone to Xiaomi**: open Quick Share on the Xiaomi, go to *Receive*, and choose *Everyone*. Share via AirDrop from the iPhone, pick the Xiaomi, and accept on the Xiaomi; files are saved to `Download/Quick Share`.
- **Xiaomi to iPhone**: set AirDrop on the iPhone to *Everyone for 10 Minutes* and keep the screen on. Share via Quick Share, pick the iPhone, and accept on the iPhone.

## Troubleshooting

Run the module action first; boot logs are in `/data/adb/modules/xiaomi_global_airdrop/service.log`.

| Problem | What to do |
|---|---|
| `No active metamodule` during install | Install or enable a metamodule, **reboot**, then reinstall this module. |
| `Module files mounted: NO` | Same as above, and verify the metamodule does not exclude this module. |
| `Status: Ready`, but no iPhone appears | Check the *Everyone* settings, Wi-Fi, Bluetooth, and Zygisk Next. Keep Google Play services and Quick Share Extension out of the Zygisk Next deny list and metamodule exclusions. GMS Tweaks, if installed, must be v2.2.1 or newer. |
| `Status: Failed` or `Stock Wi-Fi` | Reboot. After two failed boots in a row, the next one uses the stock driver and shows `Stock Wi-Fi`, so Wi-Fi keeps working. To retry then, run the action and reboot. |
| Stopped working after a system update | The kernel likely changed, disabling the module (`Stock Wi-Fi`) until an updated build supports it. |
| Sending to iPhone is slow | iPhone shares its Wi-Fi with AirDrop, so pause videos and downloads on the iPhone. |
| Wi-Fi drops during transfer | Normal: Quick Share Extension may disconnect Wi-Fi while running, and the second dual Wi-Fi link pauses during discovery or transfer before returning a few seconds later. |
| Sharing from a file manager fails | Hide My Applist may hide that app from Quick Share Extension; remove it from the scope or share from another app. |
| Received video missing in gallery | It keeps its original recording date, so check that date or `Download/Quick Share`. |

## How it works

    GMS Quick Share -> com.google.android.mosey (Quick Share Extension)
      -> IMoseyService -> mosey_server -> libmosey_daemon_ffi.so (userspace AWDL)
      -> nl80211 vendor commands + radiotap frames -> wonder.ko -> Wi-Fi driver/firmware

Xiaomi global ROMs ship the Mosey native service and its SELinux policy. This repository provides the rest:

| Part | Purpose |
|---|---|
| `kernel/` | Builds the Peach v2 Wi-Fi driver with Wonder support and `wonder.ko` from [MiAirDrop](https://github.com/wxxsfxyzm/MiAirDrop) with the patches below. |
| `preinit/` | `fwsel` selects the Wonder-capable firmware before Wi-Fi starts and tracks unconfirmed boots. |
| `module/` | Swaps the driver at boot and makes Quick Share Extension privileged by copying it from the phone and denying unknown privileged permissions. |
| `moseylib/` | Implements the `com.google.android.moseylib` shared library as a minimal `IMoseyService` client. |
| `dualwifi/` | Pauses the second connection of Xiaomi's dual Wi-Fi during a session without changing the toggle in Settings. |
| `zygisk/` | Forces GMS nearby flags `45802344` and `45704091` so GMS uses Quick Share Extension, standing down if GMS Tweaks is active. |

### Kernel patches

- `wonder/0001-rx-tsft-fcs-amsdu.patch`: Adds the missing TSFT radiotap field, trims the trailing FCS, and drops headerless A-MSDU buffers.
- `wonder/0002-harden-vendor-commands-and-teardown.patch`: Validates vendor command attribute lengths and clears driver callbacks when the Wi-Fi driver unloads.
- `wlan/0001-allow-dual-sta.patch`: Allows sessions while Xiaomi's dual Wi-Fi holds two connections.
- `wlan/0002-restore-power-state.patch`: Manages power save across both dual Wi-Fi connections and rolls back state if session startup fails.
- `wlan/0003-keep-header-of-scattered-amsdu.patch`: Prevents double descriptor stripping on multi-buffer A-MSDUs that stalled large transfers from an iPhone.
- `wlan/0004-finish-teardown-with-stuck-tx.patch`: Completes teardown even when firmware retains frames for an out-of-range iPhone.

## Proprietary files

All code built by this repository is open source. Two Wi-Fi firmware files are not stored in git, but are bundled in release zips:

| File | Origin |
|---|---|
| `firmware/peach/amss20.bin` | Samsung Galaxy S26 Ultra Wi-Fi firmware |
| `firmware/peach/regdb_xiaomi.bin` | Xiaomi 18 Pro Max regulatory database |

`firmware/fetch.sh` fetches them from a MiAirDrop release and verifies them against `firmware/SHA256SUMS`.

## Build

GitHub Actions builds everything (`.github/workflows/build.yml`). To build manually on Linux x86_64:

    git clone https://github.com/midori01/XiaomiGlobalAirDrop && cd XiaomiGlobalAirDrop
    git submodule update --init
    git -C third_party/LSPlant submodule update --init --recursive lsplant/src/main/jni/external/dex_builder
    kernel/build.sh ~/kernel out-ko       # tens of GB
    ./build.sh out/module                 # needs ANDROID_HOME, ANDROID_NDK_HOME, JDK 17+, Ninja and CMake 4.0.2+
    firmware/fetch.sh out/firmware
    ./package.sh out/module out-ko out/firmware dist/module.zip

## License

GPL-3.0, see `LICENSE`. `kernel/` is GPL-2.0, see `kernel/COPYING`; the Wi-Fi driver keeps its ISC license. Submodules keep their own licenses.

## Credits

| Project | Author | License | Used for |
|---|---|---|---|
| [MiAirDrop](https://github.com/wxxsfxyzm/MiAirDrop) | wxxsfxyzm | GPL-3.0; kernel parts GPL-2.0 and ISC | Wonder provider for the Peach v2 driver and the Xiaomi port of `wonder.ko` |
| [Wonder](https://android.googlesource.com/kernel/common/+/refs/heads/android-mainline/drivers/android/wonder/) | Google | GPL-2.0 | Upstream AOSP driver behind `wonder.ko` |
| [Peach v2 Wi-Fi driver](https://github.com/MiCode/vendor_qcom_opensource_wlan) | Qualcomm, Xiaomi | ISC | Source of `qca_cld3_peach_v2.ko` |
| [LSPlant](https://github.com/LSPosed/LSPlant) | LSPosed | LGPL-3.0 | Java hooks in Google Play services |
| [DexBuilder](https://github.com/LSPosed/DexBuilder) | LSPosed | LGPL-3.0 | Required by LSPlant |
| [ShadowHook](https://github.com/bytedance/android-inline-hook) | ByteDance | MIT | Native hooks for LSPlant |
| [Zygisk API](https://github.com/topjohnwu/zygisk-module-sample) | topjohnwu | ISC-style | Hook loading |
| Quick Share Extension | Google | Closed source | App and AWDL service (not included; from Play Store and ROM) |

Not affiliated with Apple, Google, Qualcomm, Samsung, or Xiaomi.

# 小米国际版 Quick Share 隔空投送

[English](README.md) | 简体中文 | [日本語](README_JP.md) | [한국어](README_KR.md)

MidoriSU 模块，让小米国际版系统的 Google Quick Share 与苹果隔空投送（AirDrop）互传文件。仅在小米 17 Ultra（`nezha`）上实测。

## 使用条件

全部必需，安装时会自动检查缺失项。

| 条件 | 说明 |
|---|---|
| 手机 | 小米国际版，Android 16+，内核 6.12.69，Peach v2 Wi-Fi：`popsicle`、`pandora`、`nezha`、`myron`、`pudding` |
| 系统 | 须自带 `/system_ext/bin/mosey_server`、`/system_ext/lib64/libmosey_daemon_ffi.so`、`/system_ext/etc/init/mosey.rc` |
| [MidoriSU](https://github.com/midori01/KernelSU) | 最新版；其他 KernelSU 管理器无法安装 |
| **元模块** | 必需：KernelSU 本身不挂载模块文件，须靠[元模块](https://kernelsu.org/zh_CN/guide/metamodule.html)挂载。实测使用 [NoMount](https://github.com/maxsteeel/nomount/releases)；其他可挂载 `/product` 和 `/system_ext` 的元模块（如 [meta-overlayfs](https://github.com/KernelSU-Modules-Repo/meta-overlayfs)）未测试 |
| [Zygisk Next](https://github.com/Dr-TSNG/ZygiskNext) | 在 Google Play 服务中启用隔空投送；缺少时仅警告，但无法搜到苹果设备 |
| Quick Share Extension | `com.google.android.mosey`，从 Play 商店安装（见第 2 步） |

## 安装

按顺序操作。

1. 在 MidoriSU 中安装元模块和 Zygisk Next，然后**重启**（元模块同时只能启用一个）。
2. 安装 Quick Share Extension：搜索可能搜不到，请在手机上点[此链接](https://play.google.com/store/apps/details?id=com.google.android.mosey)并选择用 Play 商店打开（浏览器打开会报错）。若 Play 商店不提供，可从 [APKMirror](https://www.apkmirror.com/apk/google-inc/quick-share-extension/) 下载，分包格式需用 APKMirror Installer 安装。
3. 从 [Releases](https://github.com/midori01/XiaomiGlobalAirDrop/releases) 下载 `XiaomiGlobalAirDrop-v*.zip`（不是 Source code），在 MidoriSU 中安装并**重启**。每次开机 Wi-Fi 会断连重连一次，属正常现象。
4. 解锁约 1 分钟后，在 MidoriSU 中点本模块的“操作”，看到 `Status: Ready`、`Module files mounted: yes`、`privileged: yes` 即成功。

更新：直接覆盖安装新 zip 并重启。卸载：移除模块并重启，系统原厂驱动与固件不会被修改。

## 使用

两台设备均开启 Wi-Fi 和蓝牙。

- **iPhone 发给小米**：小米打开 Quick Share，在“接收”中选“所有人”。iPhone 通过隔空投送选择小米，小米点接受；文件保存至 `Download/Quick Share`。
- **小米发给 iPhone**：iPhone 将隔空投送设为“所有人（10 分钟）”并保持亮屏。小米用 Quick Share 选择 iPhone，iPhone 点接受。

## 常见问题

先点模块“操作”查看状态；开机日志位于 `/data/adb/modules/xiaomi_global_airdrop/service.log`。

| 问题 | 解决办法 |
|---|---|
| 安装提示 `No active metamodule` | 安装或启用元模块，**重启**后重新安装本模块。 |
| 显示 `Module files mounted: NO` | 同上，并确认元模块未排除本模块。 |
| 显示 `Status: Ready` 但搜不到 iPhone | 检查双方“所有人”设置、Wi-Fi 和蓝牙，以及 Zygisk Next 是否正常。确认 Google Play 服务和 Quick Share Extension 不在 Zygisk Next 排除列表或元模块排除项中。如装有 GMS Tweaks，须为 v2.2.1 或更新版本。 |
| 显示 `Status: Failed` 或 `Stock Wi-Fi` | 先重启。连续两次开机失败后，下一次开机会改用原厂驱动并显示 `Stock Wi-Fi`，Wi-Fi 照常可用；此时点一次“操作”并重启即可重试。 |
| 系统更新后失效 | 内核可能已变更，模块会自动停用（`Stock Wi-Fi`），需等待适配新内核的版本。 |
| 发给 iPhone 较慢 | iPhone 的 Wi-Fi 与 AirDrop 共用，传输时请暂停 iPhone 上的视频和下载。 |
| 传输时 Wi-Fi 断开 | 正常现象：Quick Share Extension 运行时可能断开 Wi-Fi，搜索或传输期间双 Wi-Fi 的第二路也会暂停，结束后几秒自动恢复。 |
| 从文件管理器分享失败 | 隐藏应用列表（HMA）可能对 Quick Share Extension 隐藏了该应用；将其移出作用域或换个应用分享。 |
| 相册找不到收到的视频 | 视频保留原拍摄日期，请按日期查找，或直接到 `Download/Quick Share` 查看。 |

工作原理、内核补丁、专有文件、编译、许可证及致谢见[英文说明](README.md)。

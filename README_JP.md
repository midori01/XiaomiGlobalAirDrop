# Xiaomi グローバル版向け Quick Share AirDrop

[English](README.md) | [简体中文](README_CN.md) | 日本語 | [한국어](README_KR.md)

Xiaomi グローバル版 ROM の Google Quick Share で Apple の AirDrop とファイルをやり取りする MidoriSU モジュールです。動作確認は Xiaomi 17 Ultra（`nezha`）のみです。

## 必要なもの

すべて必須です。インストール時に不足項目を確認します。

| 項目 | 説明 |
|---|---|
| 端末 | Xiaomi グローバル版 ROM、Android 16+、カーネル 6.12.69、Peach v2 Wi-Fi：`popsicle`、`pandora`、`nezha`、`myron`、`pudding` |
| ROM | `/system_ext/bin/mosey_server`、`/system_ext/lib64/libmosey_daemon_ffi.so`、`/system_ext/etc/init/mosey.rc` が同梱されていること |
| [MidoriSU](https://github.com/midori01/KernelSU) | 最新版。ほかの KernelSU マネージャーではインストール不可 |
| **メタモジュール** | 必須：KernelSU 本体はモジュールファイルをマウントしないため、[メタモジュール](https://kernelsu.org/ja_JP/guide/metamodule.html)が必要です。[NoMount](https://github.com/maxsteeel/nomount/releases) で確認済み。`/product` と `/system_ext` をマウントできる他のもの（[meta-overlayfs](https://github.com/KernelSU-Modules-Repo/meta-overlayfs) など）は未確認 |
| [Zygisk Next](https://github.com/Dr-TSNG/ZygiskNext) | Google Play 開発者サービスで AirDrop を有効化。未導入時は警告のみで Apple 端末は表示されません |
| Quick Share Extension | `com.google.android.mosey`（Play ストアから入手、手順 2 参照） |

## インストール

順番どおりに進めてください。

1. MidoriSU でメタモジュールと Zygisk Next をインストールし、**再起動**します（メタモジュールは 1 つのみ有効可）。
2. Quick Share Extension をインストールします。検索に出ないことがあるため、端末で[このリンク](https://play.google.com/store/apps/details?id=com.google.android.mosey)をタップし Play ストアで開いてください（ブラウザーではエラーになります）。入手できない場合は [APKMirror](https://www.apkmirror.com/apk/google-inc/quick-share-extension/) を利用してください（分割形式のため APKMirror Installer が必要）。
3. [Releases](https://github.com/midori01/XiaomiGlobalAirDrop/releases) から `XiaomiGlobalAirDrop-v*.zip`（Source code ではありません）をダウンロードし、MidoriSU でインストールして、**再起動**します。毎回の起動時に Wi-Fi が一度切れて再接続されますが正常です。
4. ロック解除から約 1 分後、MidoriSU でモジュールの「アクション」を実行し、`Status: Ready`、`Module files mounted: yes`、`privileged: yes` を確認します。

更新：新しい zip を上書きインストールして再起動。削除：モジュールを削除して再起動（純正ドライバー・ファームウェアは変更しません）。

## 使い方

両端末で Wi-Fi と Bluetooth をオンにします。

- **iPhone から Xiaomi へ**：Xiaomi の Quick Share の「受信」で「全員」を選択します。iPhone の AirDrop で Xiaomi を選び、Xiaomi 側で承認すると、`Download/Quick Share` に保存されます。
- **Xiaomi から iPhone へ**：iPhone の AirDrop を「すべての人（10 分間のみ）」にし、画面を点灯させたままにします。Xiaomi の Quick Share で iPhone を選び、iPhone 側で受け入れます。

## 困ったときは

まず「アクション」で状態を確認してください。起動ログは `/data/adb/modules/xiaomi_global_airdrop/service.log` です。

| 症状 | 対処 |
|---|---|
| インストール時に `No active metamodule` | メタモジュールを導入または有効化し、**再起動**してから入れ直してください。 |
| `Module files mounted: NO` | 上記に加え、メタモジュールでこのモジュールを除外していないか確認してください。 |
| `Status: Ready` なのに iPhone が出ない | 「全員」「すべての人」の設定、Wi-Fi・Bluetooth、Zygisk Next を確認してください。Google Play 開発者サービスと Quick Share Extension を Zygisk Next の拒否リストやメタモジュールの除外に入れないでください。GMS Tweaks を使う場合は v2.2.1 以降が必要です。 |
| `Status: Failed` または `Stock Wi-Fi` | まず再起動してください。2 回連続で失敗すると、次の起動から純正ドライバーに戻って `Stock Wi-Fi` と表示され、Wi-Fi は使えます。その状態で「アクション」を実行して再起動すると再試行できます。 |
| システム更新後に動かない | カーネルが変わったため自動停止（`Stock Wi-Fi`）しています。新カーネル対応版をお待ちください。 |
| iPhone への送信が遅い | iPhone は Wi-Fi を AirDrop と共有するため、転送中は iPhone の動画やダウンロードを一時停止してください。 |
| 転送中に Wi-Fi が切れる | 正常です。Quick Share Extension の動作中に切れる場合があり、検索・転送中はデュアル Wi-Fi の 2 本目も一時停止して数秒後に戻ります。 |
| ファイルマネージャーから共有できない | Hide My Applist が Quick Share Extension に対してそのアプリを隠している可能性があります。対象から外すか別のアプリから共有してください。 |
| 受信した動画がギャラリーにない | 元の撮影日が保持されるため、該当の日付または `Download/Quick Share` を確認してください。 |

仕組み、カーネルパッチ、プロプライエタリファイル、ビルド方法、ライセンス、クレジットは[英語版](README.md)を参照してください。

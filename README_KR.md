# 샤오미 글로벌 롬용 Quick Share AirDrop

[English](README.md) | [简体中文](README_CN.md) | [日本語](README_JP.md) | 한국어

샤오미 글로벌 롬의 Google Quick Share와 Apple AirDrop 간 파일 전송을 지원하는 MidoriSU 모듈입니다. Xiaomi 17 Ultra(`nezha`)에서만 테스트했습니다.

## 필요한 것

모두 필수이며 설치 시 누락 항목을 확인합니다.

| 항목 | 설명 |
|---|---|
| 휴대폰 | 샤오미 글로벌 롬, Android 16+, 커널 6.12.69, Peach v2 Wi-Fi: `popsicle`, `pandora`, `nezha`, `myron`, `pudding` |
| 롬 | `/system_ext/bin/mosey_server`, `/system_ext/lib64/libmosey_daemon_ffi.so`, `/system_ext/etc/init/mosey.rc` 기본 포함 필수 |
| [MidoriSU](https://github.com/midori01/KernelSU) | 최신 버전(다른 KernelSU 관리자에서는 설치 불가) |
| **메타모듈** | 필수: KernelSU는 모듈 파일을 직접 마운트하지 않으므로 [메타모듈](https://kernelsu.org/guide/metamodule.html)이 필요합니다. [NoMount](https://github.com/maxsteeel/nomount/releases)로 테스트했으며, `/product`와 `/system_ext`를 마운트하는 다른 메타모듈([meta-overlayfs](https://github.com/KernelSU-Modules-Repo/meta-overlayfs) 등)은 미검증 |
| [Zygisk Next](https://github.com/Dr-TSNG/ZygiskNext) | Google Play 서비스에서 AirDrop 활성화. 없으면 설치 시 경고만 표시되며 Apple 기기가 보이지 않음 |
| Quick Share Extension | `com.google.android.mosey`, Play 스토어에서 설치(2단계 참고) |

## 설치

순서대로 진행하세요.

1. MidoriSU에서 메타모듈과 Zygisk Next를 설치한 뒤 **재부팅**합니다(메타모듈은 하나만 활성화 가능).
2. Quick Share Extension을 설치합니다. 검색에 나오지 않을 수 있으니 휴대폰에서 [이 링크](https://play.google.com/store/apps/details?id=com.google.android.mosey)를 눌러 Play 스토어로 여세요(브라우저는 오류 표시). 이용 불가 시 [APKMirror](https://www.apkmirror.com/apk/google-inc/quick-share-extension/)를 사용하세요(분할 번들이므로 APKMirror Installer 필요).
3. [Releases](https://github.com/midori01/XiaomiGlobalAirDrop/releases)에서 `XiaomiGlobalAirDrop-v*.zip`(Source code 아님)을 받아 MidoriSU에서 설치하고 **재부팅**합니다. 부팅할 때마다 Wi-Fi가 한 번 끊겼다가 다시 연결되는데 정상입니다.
4. 잠금 해제 후 약 1분 뒤 MidoriSU에서 모듈 작업(Action)을 실행해 `Status: Ready`, `Module files mounted: yes`, `privileged: yes`를 확인합니다.

업데이트: 새 zip을 덮어 설치하고 재부팅합니다. 제거: 모듈을 삭제하고 재부팅합니다(순정 드라이버와 펌웨어는 수정하지 않음).

## 사용법

두 기기 모두 Wi-Fi와 블루투스를 켭니다.

- **iPhone에서 샤오미로**: 샤오미 Quick Share의 '수신'에서 '모든 사용자'를 선택합니다. iPhone AirDrop에서 샤오미를 선택하고 샤오미에서 수락하면 `Download/Quick Share`에 저장됩니다.
- **샤오미에서 iPhone으로**: iPhone AirDrop을 '모든 사람에 대해 10분 동안'으로 설정하고 화면을 켜 둡니다. 샤오미 Quick Share에서 iPhone을 선택하고 iPhone에서 수락합니다.

## 문제 해결

먼저 모듈 작업(Action)으로 상태를 확인하세요. 부팅 로그는 `/data/adb/modules/xiaomi_global_airdrop/service.log`에 있습니다.

| 문제 | 해결 방법 |
|---|---|
| 설치 중 `No active metamodule` | 메타모듈을 설치하거나 켠 뒤 **재부팅**하고 다시 설치하세요. |
| `Module files mounted: NO` | 위와 동일하며 메타모듈 제외 목록에 이 모듈이 없는지 확인하세요. |
| `Status: Ready`인데 iPhone이 안 보임 | '모든 사용자' 및 '모든 사람' 설정, Wi-Fi, 블루투스, Zygisk Next를 확인하세요. Google Play 서비스와 Quick Share Extension은 Zygisk Next 거부 목록과 메타모듈 제외 대상에서 빼세요. GMS Tweaks를 쓴다면 v2.2.1 이상이어야 합니다. |
| `Status: Failed` 또는 `Stock Wi-Fi` | 먼저 재부팅하세요. 부팅이 2회 연속 실패하면 다음 부팅부터 순정 드라이버로 돌아가 `Stock Wi-Fi`가 표시되며 Wi-Fi는 계속 작동합니다. 이때 모듈 작업을 실행하고 재부팅하면 다시 시도합니다. |
| 시스템 업데이트 후 작동 중단 | 커널 변경으로 자동 비활성화(`Stock Wi-Fi`)되었으며 새 커널 대응 버전이 필요합니다. |
| iPhone으로 전송이 느림 | iPhone이 Wi-Fi를 AirDrop과 공유하므로 전송 중에는 iPhone의 동영상 재생과 다운로드를 잠시 멈추세요. |
| 전송 중 Wi-Fi 끊김 | 정상입니다. Quick Share Extension 실행 중 끊길 수 있으며, 검색·전송 중 듀얼 Wi-Fi의 두 번째 연결도 일시 중지 후 몇 초 뒤 복구됩니다. |
| 파일 관리자에서 공유 실패 | Hide My Applist가 Quick Share Extension에 해당 앱을 숨기고 있을 수 있습니다. 적용 대상에서 빼거나 다른 앱에서 공유하세요. |
| 받은 동영상이 갤러리에 없음 | 원본 촬영 날짜가 유지되므로 해당 날짜나 `Download/Quick Share`에서 확인하세요. |

동작 원리, 커널 패치, 독점 파일, 빌드 방법, 라이선스, 크레딧은 [영어 문서](README.md)를 참고하세요.

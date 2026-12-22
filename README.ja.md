[English](README.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md)

# Pixel 8 (shiba) で Denial Mobile を動かす — Omamobile ベース

**状態: 実機（Pixel 8、slot b）で起動・動作を確認済み。ただし既知の制限あり。**
このリポジトリには、Google Pixel 8（\`shiba\`、Tensor G3 \`zuma\`）で Denial Mobile（Arch Linux ARM）を動かすためのスクリプト、カーネルパッチ、設定例と、実機で確認できた内容の記録を置いています。shiba の DTB と端末定義は、上流でまだマージされていない PR（Omamobile #1333 / linux-omamobile #389）を commit 固定で使っています。zuma の AoC 音声対応は linux-omamobile PR #313 由来です。

## 実機で確認済みの内容

SIM フリーの Pixel 8 1 台で、**slot b** に Denial Mobile を入れ、**slot a** に GrapheneOS を残した状態で確認しました。

- **起動**: slot b で Denial Mobile（Arch Linux ARM）が **EROFS** のルートファイルシステムから起動します。
- **画面**: Shoreline パネル向けのネイティブ \`gs-decon\` DRM ドライバで **1080×2400 @ 60 Hz**（DRMカード番号は起動ごとに変わります）、GPU は \`panthor\`（\`renderD128\`）。以前の simpledrm 経由を置き換えるものです。
- **画面起動の修正**: \`gs-decon\` はコネクタをプローブするまで \`DSI-1\` を "unknown" のままにします。ドロップイン [\`config/denial.service.d/10-probe-dsi.conf\`](config/denial.service.d/10-probe-dsi.conf) が \`deniald\` の起動前に \`modetest -M gs-decon -c\` を実行するため、\`deniald\` は \`gs-decon\` のカードと \`renderD128\`（\`panthor\`）を選びます。この変更後、2026-12-22 09:20（JST）以降の \`deniald\` のクラッシュは 0 回で、同日の再起動でも初回起動でUIが上がり、失敗ユニットはありませんでした。
- **音声**: \`zuma\` の AoC ドライバが音声 DSP を起動し（\`Services : 94\`）、PipeWire + ALSA UCM + WirePlumber が AoC サウンドカード \`google,shiba-aoc-snd-card\` を使います。端末自身の \`vendor_a\` から取り出した CS35L41 スピーカー保護 DSP ファームウェアを入れると、小さい音量の短い PipeWire テスト再生中に両方のアンプ（\`spi1.0\`・\`spi1.1\`）で DSP1 が起動し、以前の DSP ファームウェアエラーは出なくなりました。
- **無線と入力**: Wi-Fi、Bluetooth、タッチスクリーンが動作します。
- **デュアルスロットの安全運用**: slot a の GrapheneOS には手を加えておらず、戻り先として残っています。
- **日常利用の調整（2026-12-22〜23）**: SekaiPop の 540x1200 適応、squeekboard とドック手動トグル、節電（180秒消灯・輝度とCPU上限）、denial 0.7.6 化、DesktopView の電源キーで落ちない polkit 対策、CS40L26A によるキー振動、geoclue の Wi-Fi/IP 測位、通話音声経路の修理。詳細と設定例は [docs/progress-2026-12-23.md](docs/progress-2026-12-23.md)。
- **モデム**: バックアップ取得のうえ上流 `modem-s4-cpif` DT overlay を `vendor_kernel_boot_b` 内に適用し（slot a 不触）、**CP ONLINE** 到達と NV 供与を確認しました。SIM 未挿入のため登録・データ・通話は未検証です。
- **その後の追加（2026-12-23）**: 英・日・簡体・繁体・インドネシア語のオンデマンド IME（fcitx5 常駐は入力を壊す。`scripts/ime/` 参照）、DesktopView 対策（ワークスペース無効化・フレーム・スワイプで閉じる）、衛星 GNSS で屋内 GPS/BeiDou 捕捉（fix 未達）、カメラ超広角センサー chip ID 読取り（`imx386` 0x0386、撮影は不可）、ブートメッセージ表示（タブ区切り `console=tty0`）、節電第2弾、Tailscale 経由 SSH。ほかの Pixel 8 で再現する手順は [docs/reproduce.md](docs/reproduce.md) にまとめました。

## 既知の制限

- **モバイル通信は未検証**: モデムは CP ONLINE まで起動しますが、SIM 登録・データ・SMS・通話・VoLTE は未テストです（SIM 未挿入、日本キャリア IMS 未知、SIM PIN 解除が前提、緊急通報不可）。モデムの自動起動も未有効化です。
- **プロプライエタリなファームウェアは同梱していません**: AoC、CS35L41 スピーカー、CS40L26A 振動、Wi-Fi/Bluetooth の各ファームウェアは Google/ベンダーのファイルで、このリポジトリにもリリースにも含めていません。自分の端末から各自で取り出してください。
- スピーカー実聴は確認済み。denial 0.7.6 で入力欄がキーボード上に見えるか、DesktopView から Mobile に戻ると真っ白な件（denial 0.7.6 シェルのバグで上流修正済み・配布版未収録）、長時間待機消費は継続中です。
- カメラ撮影はまだ不可（センサー chip ID は読めるが zuma DCPHY 対応が上流に無い）、衛星 GNSS は屋外 fix 未検証、回転は不可（加速度センサーが OS に見えない）。モデムとカメラは手動ロードで再起動後は未ロードに戻ります。サスペンドは s2idle 復帰後に Wi-Fi と表示が壊れるため無効のままです。
- スロットの再試行回数については下記「スロットの再試行」を参照してください。

## カーネルソース

| リポジトリ | ブランチ | 内容 |
|---|---|---|
| [drkai-lab/linux-omamobile](https://github.com/drkai-lab/linux-omamobile/tree/pixel8-shiba-decon-aoc) | \`pixel8-shiba-decon-aoc\` | \`pixel8-erofs\`（\`d642e3b00\`）+ PR #313 から移植した zuma AoC コア 15 commit + gs-decon の Shoreline 1080×2400 モード + zuma の再生 prefill 修正。先頭は \`df00588a3\`。 |
| [drkai-lab/linux-omamobile](https://github.com/drkai-lab/linux-omamobile/tree/pixel8-erofs) | \`pixel8-erofs\` | カーネル \`00860bded\` + EROFS 設定断片。 |
| [drkai-lab/omamobile](https://github.com/drkai-lab/omamobile/tree/pixel8-shiba) | \`pixel8-shiba\` | shiba 用デバイスファイルのローカルビルドブランチ。 |

このリポジトリのカーネルパッチ（\`patches/kernel/\`）は、上記 17 commit を \`git format-patch\` にしたものです。リリースには gs-decon パッチと AoC のまとめパッチも入っています。

## リリース

| リリース | 内容 |
|---|---|
| v0.2.0 | カーネル更新: \`boot-decon-aoc.img\`（カーネル \`7.3.0-rc6-omamobile-erofs-decon-aoc+\`）、対応するモジュール、カーネル設定、カーネルパッチ、モジュール導入スクリプト、\`SHA256SUMS\`。 |
| v0.1.0-untested | 基本の書き込みセット: \`boot.img\`、\`init_boot.img\`、\`vendor_boot.img\`、\`vendor_kernel_boot.img\`、\`dtbo.img\`、\`userdata.img.zst\`、\`SHA256SUMS\`。 |

リリースイメージは**まだ公開していません**。基本イメージはテスト機向けに作ったもので、端末固有のファームウェアや認証情報を含むため非公開のままにします。再現可能な公開イメージは今後の課題です。上の表は実機で検証した内容の記録です。

## 安全な導入手順

書き込むのは **slot b だけ**にしてください。**slot a** の GrapheneOS は戻り先として残します。

- 非純正イメージが入っている状態で \`fastboot flashing lock\` を**絶対に実行しない**でください。起動しなくなり、再度アンロックできなくなるおそれがあります。
- \`fastboot -w\`（userdata を消去）を**絶対に実行しない**でください。
- slot a（\`boot_a\`、\`init_boot_a\`、\`vendor_boot_a\`、\`dtbo_a\`、slot a の bootloader/radio）には**絶対に書き込まない**でください。
- バックアップなしで \`devinfo\` を書き換えないでください。
- ブートローダーのアンロックは端末を消去します。先にバックアップしてください。

### 1. 基本の導入（v0.1.0-untested）

[docs/README-v0.1-base-install.ja.md](docs/README-v0.1-base-install.ja.md)（以前の README。英語版は [docs/README-v0.1-base-install.md](docs/README-v0.1-base-install.md)）の基本手順に従い、v0.1.0-untested のアセットをダウンロードして \`SHA256SUMS\` で検証し、\`flash.sh\` / \`flash.ps1\` を使います。これらのスクリプトは動いていない方のスロットに書き込みます。検証した端末ではそれが slot b でした。YES を入力する前にスクリプトが選んだスロットを確認し、slot b の場合だけ続行してください。

\`\`\`sh
# （リリースイメージは未公開。上記参照）
zstd -d userdata.img.zst -o userdata.img
sha256sum -c SHA256SUMS
\`\`\`

対象スロットの bootloader と radio は公式の GrapheneOS インストール zip から取り出すもので、ここでは再配布していません（SOURCES.md 参照）。

### 2. カーネル更新（v0.2.0）

\`\`\`sh
# （リリースイメージは未公開。上記参照）
sha256sum -c SHA256SUMS
\`\`\`

先に端末上でモジュールを入れます（追加のみ。古いモジュールのディレクトリは残ります）。

\`\`\`sh
sudo bash install-aoc-modules.sh modules-7.3.0-rc6-omamobile-erofs-decon-aoc+.tar.zst
\`\`\`

戻せるように現在の \`boot_b\` を保存しておき、fastboot で slot b だけに書き込みます。

\`\`\`
fastboot getvar current-slot
fastboot flash boot_b boot-decon-aoc.img
fastboot --set-active=b
fastboot reboot
\`\`\`

### 3. 自分の端末からファームウェアを取り出す

端末自身の \`vendor_a\` を**読み取り専用**でマウントし、必要なファイルをコピーします。以下は概略です（パーティションの位置は端末ごとに異なるので、\`lpdump\` や \`lsblk\` で確認してください）。

\`\`\`sh
sudo mount -o ro /dev/disk/by-partlabel/vendor_a /mnt/vendor_a
sudo install -d /usr/lib/firmware/updates/cirrus
sudo cp -a /mnt/vendor_a/firmware/*cs35l41* /usr/lib/firmware/updates/cirrus/
sudo umount /mnt/vendor_a
\`\`\`

AoC ファームウェア \`aoc.bin\` も同様に自分の vendor イメージから取り出します。Wi-Fi/Bluetooth ファームウェアは、Omamobile の \`tools/extract-vendor-firmware\` で自分の factory image から取り出すこともできます。これらのファイルはどこにもアップロードしないでください。

### 4. 画面起動用ドロップイン

\`\`\`sh
sudo install -D -m644 config/denial.service.d/10-probe-dsi.conf /etc/systemd/system/denial.service.d/10-probe-dsi.conf
sudo systemctl daemon-reload
\`\`\`

shiba の AoC カード用の UCM と WirePlumber の設定例は \`config/audio/\` にあります（Omamobile 由来、MIT）。

## スロットの再試行

「起動成功」の印が付かないスロットは、起動のたびに再試行回数が 1 減り、 もう一方のスロットに戻ります。このリスクと対策は、このリポジトリの以前の説明に書かれています。ときどき \`fastboot getvar slot-retry-count:b\` を確認してください。

## GrapheneOS に戻す

fastboot で \`fastboot --set-active=a\`、続いて \`fastboot reboot\`。スロットを切り替えると userdata は消去されます。

## ライセンス

Copyright (C) 2026 Kai (UltraAI)。[LICENSE](LICENSE) と [SOURCES.md](SOURCES.md) を参照してください。カーネルのコードは GPL-2.0、Omamobile の音声設定ファイルは MIT です。

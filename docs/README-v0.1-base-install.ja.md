# Pixel 8 (shiba) で Denial Mobile を動かす — Omamobile 応用版

**状態: 実機未検証 (UNTESTED ON HARDWARE)。** 確認したのはボックス上でのビルド・イメージ内容・チェックサムだけです。
shiba の DTB と端末定義は、上流でまだ**マージされていない** PR (Omamobile #1333 / linux-omamobile #389) を commit 固定で使っています。

## 中身
- boot / init_boot / vendor_boot / vendor_kernel_boot / dtbo: Omamobile の `bin/omamobile images` で生成 (PR #1333 の device/shiba/device.conf)
  - カーネル: 公開パッケージ linux-omamobile 7.3.0-rc6-omamobile-g00860bdedea4 (husky / akita と同じカーネル)
  - DTB: linux-omamobile PR #389 (c7e4b76d) の zuma-shiba.dtb。pkg_mode が未確認なので /soc_compatible は B0/B1 × FOPLP/IPOP の 4 候補
  - dtbo: board id 0x40306 / rev 0x10000 (Google の zuma-shiba-mp.dts と同じ)
  - AVB: AOSP テスト鍵のハッシュフッター (boot 64MiB / init_boot 8MiB)。rollback index 1796428800、security patch 2026-12-05 (PR の値)
  - 起動失敗時は initramfs のシェルで止まる (INITRAMFS_USB_RECOVERY=no)
- userdata.img (Android sparse): Denial 公式 denial-mobile-2026.12.06 の rootfs + 上記カーネルのモジュール + omamobile-device-shiba のファイル + **Mali GPU ファームウェア** (linux-firmware の arm/mali/arch*/mali_csffw.bin、Arm ライセンス同梱。panthor が必要とする。リリース更新 2026-12-13 で追加)。
  ファイルシステムのラベルは omamobile-root (初回起動で initramfs が userdata いっぱいまで拡張する)。
  Google アプリ追加分 (droidloom-gapps) は配布条件が不明なので除去。Droidloom 本体は残している。

## 必要なもの
- **SIM フリー (Google ストア版) の Pixel 8**。キャリア版はアンロックできないことがある
- データ通信できる USB-C ケーブル、PC の fastboot (Android SDK Platform-Tools)。Windows は 7-Zip、Linux は zstd と sha256sum
- Wi-Fi/BT ファームウェアを取り出すための **自分の端末用 Factory Image** (https://developers.google.com/android/images#shiba)
- GrapheneOS 最新版の install zip (bootloader と radio を取り出すため。下の「ファームウェアの取得」)。リポジトリにも GitHub リリースにも入れていません

## 0. GrapheneOS を使っている場合 (重要)
- GrapheneOS は普通ブートローダーを**再ロック**して使っています。このセットを書くには `fastboot flashing unlock` が必要で、
  **その時点で端末の中身はすべて消えます**。写真・2FA・Signal などは先に退避してください。Denial を書くときも userdata が消えます。
- **先に GrapheneOS を最新版にしてください** (設定 → システム → システムアップデート。何回か続くことがあります)。
  更新が済むと、今動いている側のスロットが入れ替わります。Denial はその「**動いていない方のスロット**」に書き、動いている側の GrapheneOS は戻り先として残ります。
  flash.sh / flash.ps1 が現在スロットを調べて、書き込み先 (a か b) を自分で決めます。
- スクリプトは、書き込み先の bootloader と radio を **GrapheneOS 最新版と同じ版** (下の firmware/ の 2 ファイル) にそろえてから Denial のイメージを書きます。
  Pixel 8 系は「非アクティブなスロットの bootloader が古いと起動不能になり得る」と Google が警告しているためです。
  書いたあと版が合わなければ、ブートイメージを書く前に止まります。
- 今動いているスロットが「起動不能」の印付きのときは中止します (失敗しても戻れないため。`-Force` / `FORCE=1` でだけ無効にできますが非推奨)。書き込み先スロットに古い GrapheneOS が残っていても、それは上書きされます (今動いている側が最新の GrapheneOS で戻り先になるため)。
- 手順: GrapheneOS の 設定 → システム → 開発者向けオプション → OEM ロック解除 を ON (インターネット接続が必要なことがある)
  → 電源オフ → 電源 + 音量下 で fastboot → `fastboot flashing unlock` → 端末で承認。
- **`fastboot flashing lock` は絶対に打たないこと** (第 3 章)。

## 1. ダウンロードと確認
リリース: https://github.com/drkai-lab/pixel8-denial/releases/tag/v0.1.0-untested (非公開。`gh` で取得)

### Windows (PowerShell)
```powershell
mkdir C:\pixel8-denial; cd C:\pixel8-denial
gh repo clone drkai-lab/pixel8-denial repo
gh release download v0.1.0-untested -R drkai-lab/pixel8-denial
Copy-Item repo\flash.ps1 .
& "C:\Program Files\7-Zip\7z.exe" x -y userdata.img.zst
foreach ($line in Get-Content SHA256SUMS) { $h,$n = $line -split '\s+',2; if (Test-Path $n) { "{0}  {1}" -f ($(if ((Get-FileHash -Algorithm SHA256 $n).Hash.ToLower() -eq $h) {"OK"} else {"NG"}), $n) } }
```
### Linux
```sh
gh release download v0.1.0-untested -R drkai-lab/pixel8-denial
zstd -d userdata.img.zst -o userdata.img
sha256sum -c SHA256SUMS
```

### ファームウェアの取得 (bootloader と radio)
GrapheneOS 公式の install zip から 2 ファイルだけを取り出して `firmware` フォルダに置きます。署名の確認つきです。
(2026-12-14 時点の最新版 = 2026121000。`https://releases.grapheneos.org/shiba-stable` の先頭が版番号。新しい版が出ていたら、スクリプトの BL_VER / RADIO_VER と SHA256SUMS の firmware 行も更新が必要です。このセットは下の版を前提にしています)

Windows (PowerShell。OpenSSH と tar は Windows 標準):
```powershell
mkdir firmware; cd firmware
curl.exe -fO https://releases.grapheneos.org/shiba-install-2026121000.zip
curl.exe -fO https://releases.grapheneos.org/shiba-install-2026121000.zip.sig
curl.exe -fo allowed_signers https://grapheneos.org/allowed_signers
Start-Process -Wait -NoNewWindow -RedirectStandardInput shiba-install-2026121000.zip ssh-keygen -ArgumentList '-Y verify -f allowed_signers -I contact@grapheneos.org -n "factory images" -s shiba-install-2026121000.zip.sig'
# → Good "factory images" signature for contact@grapheneos.org ... と出ること
tar -xf shiba-install-2026121000.zip --strip-components=1 -C . 'shiba-install-2026121000/bootloader-shiba-ripcurrent-17.0-16433839.img' 'shiba-install-2026121000/radio-shiba-g5300i-260818-261007-b-16536936.img'
cd ..
```
Linux:
```sh
mkdir -p firmware && cd firmware
curl -fO https://releases.grapheneos.org/shiba-install-2026121000.zip
curl -fO https://releases.grapheneos.org/shiba-install-2026121000.zip.sig
curl -fo allowed_signers https://grapheneos.org/allowed_signers
ssh-keygen -Y verify -f allowed_signers -I contact@grapheneos.org -n "factory images" -s shiba-install-2026121000.zip.sig < shiba-install-2026121000.zip
unzip -j shiba-install-2026121000.zip 'shiba-install-2026121000/bootloader-shiba-*.img' 'shiba-install-2026121000/radio-shiba-*.img'
cd ..
```
SHA256SUMS に `firmware/…` の行があるので、上のイメージ確認と同じ方法で確認できます (flash スクリプトも書き込み前に確認します)。
allowed_signers 自体の正当性は GrapheneOS の公式手順 (https://grapheneos.org/install/cli) の方法で確認できます。

## 2. 書き込み
スクリプト (flash.sh / flash.ps1) は、8 ファイル (6 イメージ + firmware 2 つ) の存在と sha256、fastboot の端末が 1 台だけか、product が shiba か、アンロック済みかを確かめます。
次に現在スロットを調べ、**動いていない方のスロット `<t>`** を書き込み先にします (b で動いていれば a、a で動いていて b が起動不能なら b)。
書き込み先と bootloader/radio の版を表示し、**YES と入力したときだけ**次の順に書きます。コマンドが 1 つでも失敗するか、版が合わなければそこで止まり、戻し方を表示します。
Linux/macOS: `./flash.sh`、Windows: `powershell -ExecutionPolicy Bypass -File .\flash.ps1`。中身は次と同じです。
```
fastboot flash --slot=<t> bootloader firmware/bootloader-shiba-ripcurrent-17.0-16433839.img
fastboot --set-active=<t>
fastboot reboot-bootloader
(version-bootloader が ripcurrent-17.0-16433839 になったか確認)
fastboot flash --slot=<t> radio firmware/radio-shiba-g5300i-260818-261007-b-16536936.img
fastboot reboot-bootloader
(version-baseband が g5300i-260818-261007-B-16536936 になったか確認)
fastboot flash boot_<t> boot.img
fastboot flash init_boot_<t> init_boot.img
fastboot flash vendor_boot_<t> vendor_boot.img
fastboot flash vendor_kernel_boot_<t> vendor_kernel_boot.img
fastboot flash dtbo_<t> dtbo.img
fastboot flash userdata userdata.img
fastboot --set-active=<t>
fastboot reboot
```
vbmeta・devinfo・persist などには一切書きません。bootloader と radio は、書き込み先スロットだけに GrapheneOS と同じ版を書きます (動いている側は触りません)。

## 3. 絶対にやってはいけないこと
- **純正/GrapheneOS 以外のイメージが残った状態で `fastboot flashing lock` を打たない。** 起動不能になり、アンロックし直せなくなる文鎮化の典型です。
  ロックするのは、GrapheneOS の Web インストーラーか flash.android.com で全スロットを戻した後だけ。
- bootloader / radio を手で古い版に書き換えない (スクリプトは GrapheneOS 最新版と同じ版しか書かない) (アンチロールバック)。
- devinfo を書き換えるツール (omamobile-bootctl など) を使わない。

## 4. スロット b の再試行と初期化のリスク (Omamobile #125 と同種)
- 書き込み先のスロットは「起動成功」の印が付かないので、起動のたびに ABL の再試行回数 (3 回) が 1 ずつ減ります。
  使い切ると元のスロット (GrapheneOS) に戻り、**GrapheneOS が userdata を初期化して Denial が消えます**。
  PR #1333 の作者の Pixel 8 でも、実際に 2 回初期化されています。
- 対策 (未検証): 再起動の回数を減らす。ときどき fastboot に入り `fastboot getvar slot-retry-count:b` を確認し、
  減っていたら `fastboot --set-active=<書き込み先>` で 3 に戻す。

## 5. 元に戻す
- 応急処置: fastboot で `fastboot --set-active=<元のスロット>` → `fastboot reboot` (GrapheneOS が起動し、userdata は初期化される)。
- GrapheneOS に完全に戻す: https://grapheneos.org/install/web (Web インストーラー) で入れ直し、最後に再ロック。
- 純正 Android に戻す: https://flash.android.com で shiba の最新ビルドを書き込む。

## 6. 起動後にやること / 既知の制限
- **Wi-Fi/BT/ハプティクスなどの Google 独自ファームウェアは同梱していません。** 自分の Factory Image から
  Omamobile の `tools/extract-vendor-firmware -d shiba -o fw <shiba の factory zip>` で取り出してください (PR #1333 のツール。docs/pins.txt の commit を使う)。
  端末の /usr/lib/firmware に置くのは **brcm/ (Wi-Fi) と BT の hcd だけ**にしてください。**aoc.bin、sensors、cirrus 系は置かないこと**:
  aoc.bin があると起動時に omamobile-shiba-aoc が AoC を起動しようとしますが、このセットのカーネルには zuma の AoC ドライバがなく (linux-omamobile #313 未マージ)、
  ハングすると起動 1 回分 (slot B の 3 回の再試行の 1 つ) を失います。
- **GPU ファームウェアは同梱済み** (Arm の再配布ライセンス。/usr/share/licenses/linux-firmware-mali/)。
- **音声 (AoC)**: AoC ドライバは公開カーネルに未マージ (linux-omamobile #313) のため、このセットでは鳴らない見込み。
- **パネル**: PR の DTS は 8 Pro 用 hk3 ドライバを「ブートローダーの設定のまま」流用。輝度や 120Hz は未対応の可能性。
- **電池**: PR の DTS は 8 Pro の 4950mAh の値 (実機は 4485mAh)。充電は 4.2V / 1.485A に抑えた保守的な設定。
- **カーネルと DTB の差**: カーネルは公開パッケージ (00860bde)、DTB は PR #389 (その 91 コミット後のツリー基準)。PR 作者の実機カーネルとは別物。
- **GPU**: Mali-G715 (panthor)。Denial に必要な EGL_ANDROID_native_fence_sync が出るかは未確認。
- 通話・SMS・GNSS・センサー・カメラ・サスペンドは PR 側でも未動作。Droidloom も未確認 (Google アプリなし)。

## 変更履歴
- v0.1.0-untested 更新 (2026-12-13、タグは据え置き): 点検で見つかった問題の修正。userdata に Mali ファームウェアを追加。flash.ps1 を Windows PowerShell 5.1 で動くよう修正 (stderr の扱い、BOM)。flash.sh / flash.ps1 に、ファイル存在・端末 1 台・スロット a の確認を追加。AoC の注意を追記。

- 2026-12-14: 書き込み先を「動いていない方のスロット」に一般化 (GrapheneOS が OTA で b に移っていても a に書ける)。書き込み先に GrapheneOS 最新版 (2026121000) の bootloader と radio を先に書き、版を確認してから Denial を書く手順を追加。firmware/ の取得と署名確認の手順を追記。

## ビルドの再現
`scripts/build-all.sh` (使ったコマンドの書き起こし。通しでは再実行していない)。固定した commit は docs/pins.txt と SOURCES.md。

## ライセンス
LICENSE と SOURCES.md を参照。

# Reproducing this setup on another Pixel 8 (shiba)

This page collects what was verified on one SIM-free Pixel 8 and the order
that worked. It is a reproduction guide, not a one-click installer: release
images are not published (they contain device-specific firmware and
credentials), so you build from the pinned sources and extract firmware
from your own device.

## Safety rules (do not skip)

- Only write **slot b**. Keep a working Android/GrapheneOS on **slot a** as
  the way back; never write `boot_a`, `vbmeta_a` or other slot-a partitions.
- Never run `fastboot flashing lock` with non-stock images installed, and
  never run `fastboot -w`.
- Before any partition write: back up the full partition and the modem NV
  partitions, verify hashes on both sides, and keep a rescue image ready.
  Write only the head of `vendor_kernel_boot_b` (`dd conv=notrunc`) so the
  AVB footer survives, then read back and compare hashes before rebooting.
- Never extract a module tarball into `/`. GNU tar replaces the `/lib`
  symlink with a real directory and every new `exec` fails. Stage the
  tarball elsewhere, verify a sha256 manifest, move the module tree into
  place, run `depmod`, and only then write the matching boot image.
- Suspend is not usable: s2idle resumes but breaks Wi-Fi and the display.
  Keep `AllowSuspend=no` and do not retry freeze/suspend.
- Proprietary firmware (AoC, speaker, haptics, Wi-Fi/Bluetooth, camera
  tuning) is never redistributed here. Extract it from your own device's
  vendor image, read-only, and keep it on the device.

## Base system

1. Follow the base install notes
   ([README-v0.1-base-install.md](README-v0.1-base-install.md)) and the
   kernel sources/pins in the README. Denial Mobile (Arch Linux ARM) runs
   from an EROFS rootfs on slot b; display is `gs-decon` 1080x2400@60 with
   the `panthor` GPU.
2. Add the display start-up drop-in
   (`config/denial.service.d/10-probe-dsi.conf`) so `deniald` picks the
   right DRM card, and the audio examples in `config/audio/`.
3. Upgrade denial to 0.7.6 and set `osk.resizeApps=true`,
   `apps.scale=1.0`. Install squeekboard as a user service
   (`config/systemd/squeekboard.service`); denial's built-in keyboard does
   not appear in terminal-type apps (upstream issue #461), so a dock toggle
   (`scripts/osk/osk-toggle`) helps.
4. SekaiPop: upstream components work as-is; only the mobile shell file is
   local (resolution-aware layout for the 540x1200 logical size). There is
   no settings UI; a launcher entry opening the shell file in an editor,
   plus a restart entry, is the practical setup.
5. DesktopView fixes: `layout.workspacesEnabled=false` (the workspace
   indicator overlaps the GPU pill and punch-hole at 540 logical px),
   `layout.windowFrames=true` (close buttons), a three-finger swipe-down
   `closeWindow` shortcut, and the polkit rule in `config/polkit/` so the
   power button cannot shut the phone down from DesktopView. Returning to
   Mobile view occasionally shows a white screen; that is a denial 0.7.6
   shell bug fixed upstream but not in the packaged release yet.

## Power

Screen-off standby measured about 2.2 W before tuning; the platform, not
apps, dominates (no cpuidle, display interrupts continue with the screen
off). What helped: 180 s idle screen-off, brightness 40%, Bluetooth off,
CPU frequency caps and PCIe ASPM powersupersave
(`config/systemd/pixel8-power-tune.service`), then a second round:
schedutil `rate_limit_us` 1500 to 10000, GPU devfreq polling 50 to 250 ms,
and a watcher that lowers CPU caps further while the display is off
(little 820 / mid 578 / big 880 MHz) and restores them on wake. "Charging
but Discharging" usually just means the charger input limit (900 mA) is
below consumption; use a stronger PD charger. Long standby drain on
battery is still unmeasured.

## IME: English / Japanese / Simplified / Traditional / Indonesian

Do **not** run fcitx5 resident. On this compositor a resident fcitx5 grabs
the input method, its virtualkeyboard add-on fights squeekboard, and keys
stop reaching apps in every language. D-Bus auto-activation and the XDG
autostart entry will also restart it behind your back.

The working setup is on-demand (scripts in `scripts/ime/`):

- Packages: `fcitx5`, `fcitx5-mozc`, `fcitx5-chinese-addons`,
  `fcitx5-configtool` (settings GUI), squeekboard.
- Block D-Bus auto-activation with a user service override
  (`Exec=/bin/false`) and reload the bus config; mask the XDG autostart
  entry (`Hidden=true`).
- `ime-switch` cycles US -> Japanese (Mozc) -> Simplified Chinese
  (Pinyin) -> Traditional Chinese (Pinyin + chttrans) -> Indonesian
  (keyboard-id) -> US. fcitx5 runs only for non-US; selecting US stops it
  completely and returns to plain squeekboard input. A 20 s watchdog kills
  any stray fcitx5 while the state is US.
- Keyboard display follows the language via custom squeekboard layouts
  with a language label bar (`scripts/ime/layouts/`), all five
  input-sources registered so the globe key cycles, and a watcher that
  makes the fcitx5 IM follow globe-key changes.
- Traditional Chinese uses Pinyin input with simplified-to-traditional
  conversion, not Zhuyin.

Verified by key-event injection: Mozc, Pinyin and Traditional Pinyin
commit text; US stops fcitx5. Real-tap candidate-window behaviour still
needs on-device checking. If input ever sticks, cycle back to US.

## Modem, GNSS, camera (manual-load, in progress)

These need device-tree overlays inside `vendor_kernel_boot_b`. Apply them
in order (modem, then GNSS, then camera), rebuilding on top of the
previous DTB each time, with backups and read-back hash checks.

- **Modem**: the upstream `modem-s4-cpif` overlay plus staged module
  loading and the omamobile userspace stack reached CP ONLINE with NV
  provisioning verified. No SIM was inserted, so registration, data, SMS,
  calls and VoLTE are unverified; SIM PIN must be off and emergency calls
  are unsupported. The modem does not auto-start on boot.
- **Satellite GNSS**: the `gnss-s2-21` overlay on top of the modem DTB,
  the `bcm4775x-gnss` driver (blacklisted, loaded on demand),
  omamobile-gnss and a vendor chroot hand-built from the phone's own
  vendor/system images. Indoors it saw GPS and BeiDou satellites but got
  no fix; outdoor fix is unverified. Wi-Fi/IP positioning via geoclue
  works today (see `config/geoclue/`); note Wi-Fi positioning sends
  nearby AP BSSIDs to the positioning service.
- **Camera**: stage-1 device tree plus kernel work (clock/GPIO/sec-acpm)
  read the ultra-wide sensor's chip ID (`imx386`, model `0x0386`) with
  modules loaded manually. Taking photos is still impossible: there is no
  zuma DCPHY variant upstream yet, and link/lane details are unconfirmed.
  Do not flash camera stages with guessed values.

## Boot messages

The bootloader strips every space-separated `console=` token from the DTB
bootargs and appends `splash ... console=null`, so only the penguin logo
shows. Putting `console=tty0` at the end of bootargs separated by a
**tab** survives the bootloader parser and the kernel accepts it. Add
`plymouth.enable=0 loglevel=7` as well. Keep the tab form whenever the DTB
is regenerated.

## Remote SSH over Tailscale

Install Tailscale, sign in on the phone, and make sshd listen on the
tailnet address as well as LAN/USB (example in `config/tailscale/`; use
your own tailnet IP). Set `net.ipv4.ip_nonlocal_bind=1` so sshd can bind
before the tailnet address exists at boot. Keep key-only authentication.
Verified from another tailnet host with a direct connection; reboot
recovery and DERP-only paths are unverified. If a VPN client on the
connecting host interferes, exclude Tailscale via its split tunnel.

## Known walls

- No SIM registration/data/VoLTE verification yet; modem and camera are
  manual-load and return to unloaded after reboot.
- Camera capture blocked on the zuma DCPHY variant; satellite fix
  unverified outdoors; accelerometer invisible to the OS (no rotation);
  suspend unusable; DesktopView white screen waits for the next denial
  release.
- The unlocked-bootloader warning screen cannot be removed safely
  (re-locking is dangerous, ABL cannot be patched). It normally dismisses
  itself after about ten seconds if you do not press power.

---

# ほかの Pixel 8 (shiba) で再現する

SIM フリーの Pixel 8 1 台で確認できた内容と、うまくいった順序の記録です。
一発インストーラではありません。リリースイメージは端末固有の
ファームウェアと認証情報を含むため公開しておらず、固定したソースから
ビルドし、ファームウェアは自分の端末から取り出す形になります。

## 安全ルール（省略不可）

- 書き込むのは **slot b だけ**。**slot a** には動作する
  Android/GrapheneOS を戻り先として残し、`boot_a`・`vbmeta_a` 等の
  slot a パーティションには触れない。
- 非純正イメージの状態で `fastboot flashing lock` を実行しない。
  `fastboot -w` も実行しない。
- パーティション書き込みの前に、パーティション全体とモデム NV の
  バックアップを取り、両側でハッシュを照合し、レスキューイメージを
  用意する。`vendor_kernel_boot_b` は先頭だけを `dd conv=notrunc` で
  書き、AVB フッターを残し、再起動前に読み戻し照合する。
- モジュール tarball を `/` へ直接展開しない。GNU tar が `/lib`
  シンボリックリンクを実ディレクトリに置き換え、新規 exec が全滅する。
  別所に展開して sha256 manifest を照合し、配置後に `depmod` を実行して
  から対応する boot イメージを書く。
- サスペンドは使えない。s2idle は復帰するが Wi-Fi と表示が壊れる。
  `AllowSuspend=no` のままにし、freeze/suspend を再試行しない。
- プロプライエタリなファームウェアはここでは配布しない。自分の端末の
  vendor イメージから読み取り専用で取り出し、端末内だけに置く。

## 基本システム

1. 基本導入メモ（[README-v0.1-base-install.ja.md](README-v0.1-base-install.ja.md)）
   と README のカーネルソース・ピンに従う。Denial Mobile は slot b の
   EROFS rootfs から起動し、表示は `gs-decon` 1080x2400@60、`panthor` GPU。
2. 表示起動ドロップイン（`config/denial.service.d/10-probe-dsi.conf`）と
   `config/audio/` の音声設定例を入れる。
3. denial を 0.7.6 に上げ、`osk.resizeApps=true`、`apps.scale=1.0` を
   設定する。squeekboard をユーザーユニットで導入する
   （`config/systemd/squeekboard.service`）。内蔵キーボードは
   ターミナル系アプリで出ない（上流 issue #461）ため、ドックの
   手動トグル（`scripts/osk/osk-toggle`）が役に立つ。
4. SekaiPop は上流コンポーネントがそのまま動き、ローカルなのは
   モバイル用シェルファイルだけ（540x1200 論理サイズ適応）。設定 UI は
   無いため、エディタでシェルファイルを開くランチャーと再起動
   ランチャーが実用的な構成。
5. DesktopView 対策：`layout.workspacesEnabled=false`（論理幅 540 では
   ワークスペース表示が GPU ピルとパンチホールに重なる）、
   `layout.windowFrames=true`（閉じるボタン）、3 本指下スワイプの
   `closeWindow` ショートカット、`config/polkit/` の電源キー対策。
   Mobile に戻ると時々真っ白になるのは denial 0.7.6 シェルのバグで、
   上流修正済みだが配布版には未収録。

## 電池

節電前の画面オフ待機は約 2.2W で、主因はアプリではなくプラットフォーム
（cpuidle 不在、画面オフでも続く表示割り込み）。効いた対策：180 秒
自動消灯、輝度 40%、Bluetooth オフ、CPU 上限と PCIe ASPM
（`config/systemd/pixel8-power-tune.service`）、さらに schedutil の
`rate_limit_us` 1500→10000、GPU ポーリング 50→250ms、画面オフ中だけ
CPU 上限を下げる常駐（little 820 / mid 578 / big 880 MHz）。
「充電中なのに Discharging」は入力上限 900mA に対して消費が上回る
だけのことが多いので、強い PD 充電器を使う。長時間待機の実測は未了。

## IME：英・日・簡体・繁体・インドネシア語

fcitx5 を**常駐させない**こと。このコンポジタでは常駐 fcitx5 が
input-method を掴み、virtualkeyboard アドオンが squeekboard と競合して
全言語でキーが届かなくなる。D-Bus 自動起動と XDG autostart も勝手に
再起動させる。

うまくいったのはオンデマンド方式（スクリプトは `scripts/ime/`）：

- パッケージ：`fcitx5`、`fcitx5-mozc`、`fcitx5-chinese-addons`、
  `fcitx5-configtool`（設定 GUI）、squeekboard。
- D-Bus 自動起動をユーザー用上書き（`Exec=/bin/false`）で遮断して
  バス設定をリロードし、XDG autostart をマスク（`Hidden=true`）する。
- `ime-switch` で US→日本語（Mozc）→简体中文（拼音）→繁體中文
  （拼音＋chttrans）→Indonesia（keyboard-id）→US と循環する。
  fcitx5 は非 US の時だけ起動し、US 選択で完全停止して素の
  squeekboard 入力に戻る。20 秒間隔の見張りが US 状態の迷子 fcitx5 を
  止める。
- キーボード表示は言語ラベルバー付きカスタムレイアウト
  （`scripts/ime/layouts/`）で言語に追随し、input-sources 全 5 件登録で
  地球儀キー循環が効き、地球儀キー切替に IME が追随する監視も入れる。
- 繁体字は注音ではなく拼音入力＋簡→繁変換。

キーイベント注入で Mozc・拼音・繁体字拼音の確定と US での fcitx5 停止を
確認済み。実タップでの候補表示は実機確認が残る。入力が詰まったら
US まで循環させれば復旧する。

## モデム・GNSS・カメラ（手動ロード、進行中）

いずれも `vendor_kernel_boot_b` 内 DT overlay が要る。モデム→GNSS→
カメラの順に、前段の DTB の上に積み直し、バックアップと読み戻し照合を
毎回行う。

- **モデム**：上流 `modem-s4-cpif` overlay＋段階的なモジュールロード＋
  omamobile ユーザースペースで CP ONLINE 到達、NV 供与を確認。SIM
  未挿入のため登録・データ・SMS・通話・VoLTE は未検証。SIM PIN 解除が
  前提で緊急通報は不可。自動起動は未有効化。
- **衛星 GNSS**：モデム DTB の上に `gnss-s2-21` overlay、
  `bcm4775x-gnss` ドライバ（blacklist＋オンデマンドロード）、
  omamobile-gnss と、端末自身の vendor/system から手組みした vendor
  chroot。屋内では GPS・BeiDou 衛星が見えたが fix 未達で、屋外 fix は
  未検証。geoclue の Wi-Fi/IP 測位は今も使える（`config/geoclue/`）。
  Wi-Fi 測位は周囲 AP の BSSID が測位サービスへ送られる点に注意。
- **カメラ**：stage-1 DT とカーネル作業（クロック/GPIO/sec-acpm）で
  超広角センサーの chip ID（`imx386`、model `0x0386`）を手動ロードで
  読めた。撮影はまだ不可で、上流に zuma DCPHY 対応が無く、link/レーン
  詳細も未確定。推測値でカメラ stage を焼かないこと。

## ブートメッセージ

ブートローダーは DTB bootargs のスペース区切り `console=` を全て剥がし、
後段に `splash ... console=null` を付けるため、ペンギンロゴしか出ない。
bootargs 末尾に**タブ区切り**で `console=tty0` を置くとブートローダーの
パーサを回避でき、カーネルも解釈する。`plymouth.enable=0 loglevel=7` も
足す。DTB を再生成するたびにタブ形式を維持すること。

## Tailscale 経由の SSH

Tailscale を入れて端末でサインインし、sshd が LAN/USB に加えて tailnet
アドレスでも待ち受けるようにする（例は `config/tailscale/`。自分の
tailnet IP を使う）。起動直後でも bind できるよう
`net.ipv4.ip_nonlocal_bind=1` を永続化する。鍵認証のみを維持する。
別 tailnet 端末からの直接接続を確認済み。再起動後の自動復帰と
DERP 経由は未検証。接続側ホストの VPN が干渉する場合はスプリット
トンネルで Tailscale を除外する。

## 既知の壁

- SIM 登録・データ・VoLTE は未検証。モデムとカメラは手動ロードで、
  再起動で未ロードに戻る。
- カメラ撮影は zuma DCPHY 対応待ち。衛星 fix は屋外未検証。
  加速度センサーは OS に見えず回転不可。サスペンド不可。
  DesktopView 真っ白は denial 次版待ち。
- ブートローダーアンロック警告画面は安全には消せない（再ロックは危険、
  ABL はパッチ不可）。電源キーを押さなければ約 10 秒で自動で閉じるのが
  通常の挙動。

# Pixel 8 (shiba) × Denial Mobile 調査メモ

調査日: 2026-12-13 (JST) / 調査のみ。端末への書き込みなし。
凡例: [V]=出典を開いて確認済み / [I]=推測

## 0. 結論
- **shiba の移植は既に存在する**(未マージ・オープン中)。「車輪の再開発」をせず、これに乗るのが最短。
  - 端末側: https://github.com/derekross/omamobile/pull/1333 (device/shiba/ + omamobile-device-shiba パッケージ、作者 carsaka、2026-12-09 作成、同日メンテナーが CHANGES_REQUESTED、12-10 に作者が対応コメント。その後のメンテナー返信は未確認) [V]
  - カーネル側: https://github.com/derekross/linux-omamobile/pull/389 (zuma-shiba.dts ほか 15 コミット、MERGEABLE、レビュー 0 件) [V]
  - 追加: audio https://github.com/derekross/omamobile/pull/1342 / GNSS 既定 https://github.com/derekross/omamobile/pull/1343
- PR #1333 の記載(作者の実機記録): slot B で起動、Hyprland+Omarchy シェル、**panthor が render node を提供**、1080x2400 表示、Goodix タッチ、Wi-Fi、BT、バッテリー、音、LTE 登録まで。phone-smoke の必須項目はすべて ok(2026-12-10)。ただし 1 台の自己申告で、メンテナーの検証・マージ前 [V: PR 本文 / I: 信頼度]。
- 未動作(PR 本文): 通話・SMS のアプリ経由、GNSS、センサー、カメラ、サスペンド [V]。
- Denial/Droidloom に必須の EGL_ANDROID_native_fence_sync が shiba の panthor で出るかは **未検証** [I]。9a と同じく、実機で eglinfo 確認が要る。
- 無印 8 の husky/akita イメージを流用して first light: DTB・dtbo の board id・パネル・タッチが違うので **そのままは非推奨** [I]。PR の shiba 専用 DTS を使うのが正解。

## 1. 既存作業の調査結果
### Omamobile (derekross/omamobile, linux-omamobile)
- issue #1 (https://github.com/derekross/omamobile/issues/1): 8a 向けに開かれ zuma 全体のトラッキング。husky: 起動・UFS・Omarchy 到達。akita: M1〜M5 マージ済み。ディスプレイ(M6)作業中。shiba への言及は少なく、検索 (gh search) で shiba が出るのは PR #1333/#1342/#1343 と kernel PR #389 のみ。shiba の issue は 0 件 [V]。
- ローカルクローン (e698a36, 2026-12-11) には device/shiba が無い [V]。
- Omamobile 側の方針: Omamobile は slot B のみ、devinfo への書き込みはメンテナー許可制 [V: PR #1333 レビュー、tegu PR #125 コメント]。
### 他
- postmarketOS: pmaports に google-shiba のデバイスなし(device/{testing,community,main,downstream,archived} が 404、MR 検索 shiba/zuma/tensor が 0 件)、wiki に shiba ページなし [V]。
- 上流 Linux: linux-samsung-soc の「google tensor soc support」ページに zuma/shiba の言及なし(gs101 系のみ)[V: 当該ページに zuma の語なし]。mainline に zuma DTS は無い [I]。
- Denial 公式 (https://denialwm.org/mobile/) 対応表: Pixel は 6 と 5a のみ。「公開カーネルソースとアンロック可能なブートローダー」が条件、Device requests で依頼する形 [V]。Pixel 8 は未掲載。

## 2. shiba と husky / akita の差(Google GPL: android-gs-shusky-6.1-android16)
出典: https://android.googlesource.com/kernel/devices/google/shusky/+/refs/heads/android-gs-shusky-6.1-android16/dts/ (zuma-shiba-*.dtsi / zuma-husky-*.dtsi) と Omamobile の akita/husky NOTES。

| 項目 | shiba (Pixel 8) | husky (8 Pro) | akita (8a) |
|---|---|---|---|
| SoC | zuma (Tensor G3) | 同 | 同 |
| dtbo board id/rev | 0x40306 / 0x010000 (zuma-shiba-mp.dts) [V] | 0x40206 / 0x10000 [V: Omamobile issue #1 コメント] | 0x40406 / 0x10000 [V] |
| パネル | google,bigsurf / google,shoreline (zuma-shiba-display.dtsi)、1080x2400 [V] | google,hk3、1344x2992 [V] | google,ak3a / ak3b、1080x2400 [V] |
| タッチ | Goodix "goodix,brl-d" (GT9895)、SPI20、irq gpn0-0、reset gpp21-2、panel max 1079x2399 [V] | STMicro FTS (zuma-fts-touch、st,max-coords 1343x2991) [V] | Goodix GT9895 [V: akita NOTES] |
| PMIC | S2MPG14(main) + S2MPG15(sub)。shiba 固有は spare LDO 設定のみ [V] | 同系 | 同系 |
| 充電/ゲージ/USB-C | MAX77759、電池 4485mAh (google,chg-battery-capacity) [V] | MAX77759、4950mAh | MAX77759 (husky と共通ブロック)、専用電池 [V] |
| UFS | Google DT 上 shusky 共通 (zuma-shusky-board)。実機 UFS メーカーは未確認 [I] (husky は Samsung 3.1 と Kioxia 4.0 の 2 種の報告あり [V]) | 同 | Samsung 3.1 128GB [V] |
| ベース DTB 選択 | /soc_compatible (/soc_id は無い)。shiba の pkg_mode (FOPLP=0/IPOP=1) は **未確認**、PR は 4 子ノード全部を載せて回避 [V: device.conf/DTS] | FOPLP (B0/B1) [V] | IPOP (B0/B1) [V] |
| AVB | boot 0x4000000 / init_boot 0x800000 にフッター必須 (zuma 共通) [V: akita/husky NOTES, issue #1]。shiba の rollback index はスタブ値 [?] | 同 | 同 |
| GPU | Mali-G715、panthor が render node を提供 [V: PR #1333 smoke] | 同 (Hyprland が GPU 描画) | 同 (clock 723MHz 制限) |

## 3. PR のコードで気になった点(すべて [V]=コードで確認、判断は [I])
- zuma-shiba.dts の DSI パネルは `google,hk3`(husky 用)を「ブートローダーが設定したまま動かす」スタブとして流用。shiba の実パネルは Google ソース上 bigsurf/shoreline。表示は動くが、輝度・120Hz 切替などパネル固有機能は未対応のはず [I]。
- battery ノードは husky の 4950mAh 値。Google の shiba は 4485mAh。充電電流 1485mA 上限は 0.33C 相当 [V: 値] — 実害は小さいが要修正 [I]。
- device.conf に [?] が残る(pkg_mode 不明、AVB rollback index はスタブ、実機は GrapheneOS 系 factory を slot A に入れている)。
- PR は 1 人の 1 台の記録に依存。メンテナーは「devinfo を書くな、slot マークは自分が決める」と凍結中 [V]。

## 4. 現実的な計画(最小新規作成)
再利用(そのまま): linux-omamobile ブランチ (7.3.0-rc6)、zuma SoC DTSI (clock/pinctrl/UFS/USB/PMU/watchdog/eUSB2 PHY)、AVB フッター付与と /soc_compatible のツール、initramfs、storage guard、omamobile-device パッケージ雛形。今回の 9a 用に作った flash.sh / flash.ps1 / SHA256SUMS の枠、Denial (deniald) と Droidloom の導入手順。
入手(PR を取り込む): #389 の DTS 一式 (zuma-shiba.dts, zuma-shiba-audio.dtsi, zuma.dtsi 追加分, 2 つの binding) と #1333 の device/shiba (device.conf, shiba-m1-overlay.dts, kernel.config) と omamobile-device-shiba パッケージ。
新規に書く可能性があるもの (最小): (a) shiba の実機で pkg_mode 確認後の SOC_COMPATIBLE 絞り込み、(b) 自分の factory image から dtbo の board id と AVB rollback index を確認して device.conf 更新、(c) 9a と同様の Denial/Droidloom 用 rootfs 差し替え。panel/タッチのドライバは書かない。
手順の大枠:
1. PR #389 の head (carsaka/linux-omamobile c7e4b76d) をビルド、PR #1333 head (carsaka/omamobile b368b58b) の descriptor で images を作る(9a と同じ要領)。
2. 先に QEMU 等で Denial 部分だけ見る(9a で完了済み。shiba 固有ではない)。
3. 実機: factory image を slot A に、slot B と userdata のみ書き込み(PR の記録と同じ方式)。Wi-Fi/BT/haptics 用ファームは tools/extract-vendor-firmware の shiba 対応(#1333 に含まれる)で自分の factory image から抽出 [V: ファイル一覧]。
4. 実機で eglinfo → EGL_ANDROID_native_fence_sync、panthor、Droidloom の起動確認。
工数の目安 [I]: 取り込みとビルド 0.5〜1 日、実機初回 (first light〜Hyprland) 1 日、Denial+Droidloom 検証 1〜3 日。PR が merge される前なので、ビルド固定 (commit hash) で進める。マージ待ちにしない。

## 5. リスク
- **スロット B が成功マークされない問題**(Omamobile tegu PR #125 と同種): shiba も同じ。PR #1333 の NOTES に、slot A が起動失敗を繰り返し stock に fallback して userdata が 2 回消えた実例 [V]。slot B の retry は 3 回、使い切ると stock 側が userdata を初期化。メンテナーは Pixel 8 系の devinfo マークを凍結中 [V]。対策は 9a と同じ(再起動回数を最小に、push 系で更新、`fastboot getvar slot-retry-count:b` を確認、`--set-active=b` で回復)。
- Pixel 8 系は inactive slot の古い bootloader で起動不能になる Google 警告あり [V: PR #1333 レビュー引用]。factory image を両スロットに入れてから(husky の手順、issue #1 コメント)。
- 日本のキャリア版のブートローダーアンロック: Pixel の OEM unlock はキャリア版 SKU で無効化され得る [V: grapheneos.org/install/web、"avoid carrier variants"]。日本の docomo/au/SoftBank 版 Pixel 8 の具体的な可否の一次情報は見つからず **未確認**。SIM フリー(Google ストア版)なら可。アンロックは全データ消去。
- AVB anti-rollback: rollback index を端末の現在値以上にしないと拒否される。PR は 1796428800 でスタブ [?]。
- shiba のパネルは hk3 スタブ・電池値は husky 流用。長時間運用前に見直し。
- panthor で native fence sync が出ない場合、Denial 起動不可 (9a と同じ懸念)。
- 上流 PR が差し戻し・ブランチ書き換えされる可能性 → commit 固定で保存。
- ライセンス: omamobile MIT、カーネル DTS GPL-2.0、Google の DT 由来は著作権表示を維持 [V: メンテナー方針]。

## 6. 参照
- https://github.com/derekross/omamobile/issues/1
- https://github.com/derekross/omamobile/pull/1333 , /pull/1342 , /pull/1343
- https://github.com/derekross/linux-omamobile/pull/389
- https://github.com/derekross/omamobile/pull/125 (tegu、同種の slot 問題)
- Google GPL: https://android.googlesource.com/kernel/devices/google/shusky/+/refs/heads/android-gs-shusky-6.1-android16/dts/
- https://denialwm.org/mobile/
- https://grapheneos.org/install/web
- 取得物: /workspace/pixel8-shiba/src/ (PR head の device.conf, NOTES.md, zuma-shiba.dts)

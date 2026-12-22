[English](README.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md)

# 在 Pixel 8 (shiba) 上執行 Denial Mobile — 基於 Omamobile

**狀態：已在實機（Pixel 8，slot b）上開機並執行，但有已知限制。**
本儲存庫包含在 Google Pixel 8（\`shiba\`，Tensor G3 \`zuma\`）上執行 Denial Mobile（Arch Linux ARM）所需的指令碼、核心修補和設定範例，以及在實機上已驗證內容的紀錄。shiba 的 DTB 和裝置定義來自尚未合併的上游 PR（Omamobile #1333 / linux-omamobile #389），並固定在特定 commit；zuma 的 AoC 音訊支援來自 linux-omamobile PR #313。

## 已在實機上驗證

在一台無鎖（SIM-free）Pixel 8 上驗證：**slot b** 安裝 Denial Mobile，**slot a** 保留 GrapheneOS。

- **開機**：Denial Mobile（Arch Linux ARM）在 slot b 上從 **EROFS** 根檔案系統開機。
- **顯示**：針對 Shoreline 面板的原生 \`gs-decon\` DRM 驅動程式，**1080×2400 @ 60 Hz**（DRM 卡號每次開機可能不同），GPU 為 \`panthor\`（\`renderD128\`）。取代了先前的 simpledrm 方式。
- **顯示啟動修正**：\`gs-decon\` 在探測連接器之前會讓 \`DSI-1\` 保持 "unknown"。drop-in 設定 [\`config/denial.service.d/10-probe-dsi.conf\`](config/denial.service.d/10-probe-dsi.conf) 會在 \`deniald\` 啟動前執行 \`modetest -M gs-decon -c\`，因此 \`deniald\` 會選擇 \`gs-decon\` 卡和 \`renderD128\`（\`panthor\`）。此變更之後，自 2026-12-22 09:20（JST）起 \`deniald\` 當機次數為 0；同日重新開機時 UI 一次啟動成功，沒有失敗的單元。
- **音訊**：\`zuma\` 的 AoC 驅動程式啟動音訊 DSP（\`Services : 94\`），PipeWire + ALSA UCM + WirePlumber 使用 AoC 音效卡 \`google,shiba-aoc-snd-card\`。安裝從手機本身 \`vendor_a\` 擷取的 CS35L41 喇叭保護 DSP 韌體後，在一次低音量的短 PipeWire 測試播放期間，兩個擴大器（\`spi1.0\` 和 \`spi1.1\`）的 DSP1 都已啟動，先前的 DSP 韌體錯誤不再出現。
- **無線與輸入**：Wi-Fi、藍牙和觸控螢幕可用。
- **雙 slot 安全使用**：slot a 上的 GrapheneOS 未被更動，仍可作為回復途徑。

## 已知限制

- **無法使用行動網路**：由於不支援 \`zuma\` 數據機，SIM / eSIM / 通話 / VoLTE 不可用。
- **不包含專有韌體**：\`aoc.bin\`（AoC）、CS35L41 喇叭韌體（\`cs35l41-*.wmfw\` / \`.bin\`）以及 Wi-Fi/藍牙韌體屬於 Google/廠商檔案，不包含在本儲存庫或發布中。請從您自己的裝置自行擷取（見下文）。
- 喇叭的實際聆聽測試，以及部分桌面調整（例如螢幕鍵盤和橫向時應用程式視窗大小）仍在進行中。
- 不支援通話、簡訊、GNSS、感測器、相機和休眠。
- 關於 slot 重試次數，見下文「Slot 重試」。

## 核心原始碼

| 儲存庫 | 分支 | 內容 |
|---|---|---|
| [drkai-lab/linux-omamobile](https://github.com/drkai-lab/linux-omamobile/tree/pixel8-shiba-decon-aoc) | \`pixel8-shiba-decon-aoc\` | \`pixel8-erofs\`（\`d642e3b00\`）+ 從 PR #313 移植的 15 個 zuma AoC 核心 commit + gs-decon 的 Shoreline 1080×2400 模式 + zuma 播放 prefill 修正。最新為 \`df00588a3\`。 |
| [drkai-lab/linux-omamobile](https://github.com/drkai-lab/linux-omamobile/tree/pixel8-erofs) | \`pixel8-erofs\` | 核心 \`00860bded\` + EROFS 設定片段。 |
| [drkai-lab/omamobile](https://github.com/drkai-lab/omamobile/tree/pixel8-shiba) | \`pixel8-shiba\` | shiba 裝置檔案的本機建置分支。 |

本儲存庫中的核心修補（\`patches/kernel/\`）是上述 17 個 commit 的 \`git format-patch\` 檔案。發布中還包含 gs-decon 修補和合併後的 AoC 修補。

## 發布

| 發布 | 內容 |
|---|---|
| v0.2.0 | 核心更新：\`boot-decon-aoc.img\`（核心 \`7.3.0-rc6-omamobile-erofs-decon-aoc+\`）、對應模組、核心設定、核心修補、模組安裝指令碼、\`SHA256SUMS\`。 |
| v0.1.0-untested | 基礎刷寫套件：\`boot.img\`、\`init_boot.img\`、\`vendor_boot.img\`、\`vendor_kernel_boot.img\`、\`dtbo.img\`、\`userdata.img.zst\`、\`SHA256SUMS\`。 |

發布映像**尚未公開**。基礎映像是為測試機製作的，包含裝置專屬韌體和憑證，因此保持私人；可重現的公開映像是後續工作。上表記錄的是實機驗證過的內容。

## 安全安裝步驟

只寫入 **slot b**。保留 **slot a** 上的 GrapheneOS 作為回復途徑。

- 在安裝了非官方映像的情況下，**絕對不要**執行 \`fastboot flashing lock\`。手機可能無法開機，並且無法再次解鎖。
- **絕對不要**執行 \`fastboot -w\`（會清除 userdata）。
- **絕對不要**寫入 slot a（\`boot_a\`、\`init_boot_a\`、\`vendor_boot_a\`、\`dtbo_a\`，以及 slot a 的 bootloader/radio）。
- 沒有備份時不要改寫 \`devinfo\`。
- 解除引導程式鎖定會清除手機資料。請先備份。

### 1. 基礎安裝（v0.1.0-untested）

依照 [docs/README-v0.1-base-install.md](docs/README-v0.1-base-install.md)（先前的 README，英文；日文版為 [docs/README-v0.1-base-install.ja.md](docs/README-v0.1-base-install.ja.md)）中的基礎步驟，下載 v0.1.0-untested 的檔案，用 \`SHA256SUMS\` 驗證，然後使用 \`flash.sh\` / \`flash.ps1\`。這些指令碼會寫入未在執行的那個 slot；在已驗證的手機上是 slot b。輸入 YES 之前請確認指令碼選擇的 slot，只有是 slot b 時才繼續。

\`\`\`sh
# （發布映像尚未公開，見上）
zstd -d userdata.img.zst -o userdata.img
sha256sum -c SHA256SUMS
\`\`\`

目標 slot 的 bootloader 和 radio 來自官方 GrapheneOS 安裝 zip，此處不再散布（見 SOURCES.md）。

### 2. 核心更新（v0.2.0）

\`\`\`sh
# （發布映像尚未公開，見上）
sha256sum -c SHA256SUMS
\`\`\`

先在手機上安裝模組（只做新增，舊的模組目錄會保留）：

\`\`\`sh
sudo bash install-aoc-modules.sh modules-7.3.0-rc6-omamobile-erofs-decon-aoc+.tar.zst
\`\`\`

先保存目前的 \`boot_b\` 以便回復，然後在 fastboot 中只寫入 slot b：

\`\`\`
fastboot getvar current-slot
fastboot flash boot_b boot-decon-aoc.img
fastboot --set-active=b
fastboot reboot
\`\`\`

### 3. 從自己的裝置擷取韌體

以**唯讀**方式掛載手機本身的 \`vendor_a\`，複製所需檔案。以下為大致步驟（分割區位置因裝置而異，請用 \`lpdump\` 或 \`lsblk\` 確認）：

\`\`\`sh
sudo mount -o ro /dev/disk/by-partlabel/vendor_a /mnt/vendor_a
sudo install -d /usr/lib/firmware/updates/cirrus
sudo cp -a /mnt/vendor_a/firmware/*cs35l41* /usr/lib/firmware/updates/cirrus/
sudo umount /mnt/vendor_a
\`\`\`

AoC 韌體 \`aoc.bin\` 同樣從您自己的 vendor 映像中擷取。Wi-Fi/藍牙韌體也可以用 Omamobile 的 \`tools/extract-vendor-firmware\` 從您自己的 factory image 中擷取。請不要把這些檔案上傳到任何地方。

### 4. 顯示啟動 drop-in

\`\`\`sh
sudo install -D -m644 config/denial.service.d/10-probe-dsi.conf /etc/systemd/system/denial.service.d/10-probe-dsi.conf
sudo systemctl daemon-reload
\`\`\`

shiba AoC 音效卡的 UCM 和 WirePlumber 設定範例位於 \`config/audio/\`（來自 Omamobile，MIT）。

## Slot 重試

從未被標記為「開機成功」的 slot 每次開機都會減少一次重試機會，最終會回到另一個 slot。本儲存庫先前的說明中描述了這個風險及因應方法。請不時檢查 \`fastboot getvar slot-retry-count:b\`。

## 回到 GrapheneOS

在 fastboot 中執行 \`fastboot --set-active=a\`，然後 \`fastboot reboot\`。切換 slot 會清除 userdata。

## 授權

Copyright (C) 2026 Kai (UltraAI)。參見 [LICENSE](LICENSE) 和 [SOURCES.md](SOURCES.md)。核心程式碼為 GPL-2.0；Omamobile 的音訊設定檔為 MIT。

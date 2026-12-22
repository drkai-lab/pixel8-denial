[English](README.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md)

# 在 Pixel 8 (shiba) 上运行 Denial Mobile — 基于 Omamobile

**状态：已在真机（Pixel 8，slot b）上启动并运行，但存在已知限制。**
本仓库包含在 Google Pixel 8（\`shiba\`，Tensor G3 \`zuma\`）上运行 Denial Mobile（Arch Linux ARM）所需的脚本、内核补丁和配置示例，以及在真机上已验证内容的记录。shiba 的 DTB 和设备定义来自尚未合并的上游 PR（Omamobile #1333 / linux-omamobile #389），并固定到具体 commit；zuma 的 AoC 音频支持来自 linux-omamobile PR #313。

## 已在真机上验证

在一台无锁（SIM-free）Pixel 8 上验证：**slot b** 安装 Denial Mobile，**slot a** 保留 GrapheneOS。

- **启动**：Denial Mobile（Arch Linux ARM）在 slot b 上从 **EROFS** 根文件系统启动。
- **显示**：面向 Shoreline 面板的原生 \`gs-decon\` DRM 驱动，**1080×2400 @ 60 Hz**（DRM 卡号每次开机可能不同），GPU 为 \`panthor\`（\`renderD128\`）。取代了之前的 simpledrm 方式。
- **显示启动修复**：\`gs-decon\` 在探测连接器之前会让 \`DSI-1\` 保持 "unknown"。drop-in 配置 [\`config/denial.service.d/10-probe-dsi.conf\`](config/denial.service.d/10-probe-dsi.conf) 会在 \`deniald\` 启动前执行 \`modetest -M gs-decon -c\`，因此 \`deniald\` 会选择 \`gs-decon\` 卡和 \`renderD128\`（\`panthor\`）。此更改之后，自 2026-12-22 09:20（JST）起 \`deniald\` 崩溃次数为 0；同日重启时 UI 一次启动成功，没有失败的单元。
- **音频**：\`zuma\` 的 AoC 驱动启动音频 DSP（\`Services : 94\`），PipeWire + ALSA UCM + WirePlumber 使用 AoC 声卡 \`google,shiba-aoc-snd-card\`。安装从手机自身 \`vendor_a\` 提取的 CS35L41 扬声器保护 DSP 固件后，在一次低音量的短 PipeWire 测试播放期间，两个功放（\`spi1.0\` 和 \`spi1.1\`）的 DSP1 都已启动，之前的 DSP 固件错误不再出现。
- **无线与输入**：Wi-Fi、蓝牙和触摸屏可用。
- **双 slot 安全使用**：slot a 上的 GrapheneOS 未被改动，仍可作为回退。

## 已知限制

- **无法使用移动网络**：由于不支持 \`zuma\` 调制解调器，SIM / eSIM / 通话 / VoLTE 不可用。
- **不包含专有固件**：\`aoc.bin\`（AoC）、CS35L41 扬声器固件（\`cs35l41-*.wmfw\` / \`.bin\`）以及 Wi-Fi/蓝牙固件属于 Google/厂商文件，不包含在本仓库或发布中。请从您自己的设备中自行提取（见下文）。
- 扬声器的实际听音测试，以及部分桌面调整（例如屏幕键盘和横屏时应用窗口尺寸）仍在进行中。
- 不支持通话、短信、GNSS、传感器、摄像头和休眠。
- 关于 slot 重试次数，见下文“Slot 重试”。

## 内核源码

| 仓库 | 分支 | 内容 |
|---|---|---|
| [drkai-lab/linux-omamobile](https://github.com/drkai-lab/linux-omamobile/tree/pixel8-shiba-decon-aoc) | \`pixel8-shiba-decon-aoc\` | \`pixel8-erofs\`（\`d642e3b00\`）+ 从 PR #313 移植的 15 个 zuma AoC 核心 commit + gs-decon 的 Shoreline 1080×2400 模式 + zuma 播放 prefill 修复。最新为 \`df00588a3\`。 |
| [drkai-lab/linux-omamobile](https://github.com/drkai-lab/linux-omamobile/tree/pixel8-erofs) | \`pixel8-erofs\` | 内核 \`00860bded\` + EROFS 配置片段。 |
| [drkai-lab/omamobile](https://github.com/drkai-lab/omamobile/tree/pixel8-shiba) | \`pixel8-shiba\` | shiba 设备文件的本地构建分支。 |

本仓库中的内核补丁（\`patches/kernel/\`）是上述 17 个 commit 的 \`git format-patch\` 文件。发布中还包含 gs-decon 补丁和合并后的 AoC 补丁。

## 发布

| 发布 | 内容 |
|---|---|
| v0.2.0 | 内核更新：\`boot-decon-aoc.img\`（内核 \`7.3.0-rc6-omamobile-erofs-decon-aoc+\`）、对应模块、内核配置、内核补丁、模块安装脚本、\`SHA256SUMS\`。 |
| v0.1.0-untested | 基础刷写套件：\`boot.img\`、\`init_boot.img\`、\`vendor_boot.img\`、\`vendor_kernel_boot.img\`、\`dtbo.img\`、\`userdata.img.zst\`、\`SHA256SUMS\`。 |

发布镜像**尚未公开**。基础镜像是为测试机制作的，包含设备专属固件和凭据，因此保持私有；可复现的公开镜像是后续工作。上表记录的是实机验证过的内容。

## 安全安装步骤

只写入 **slot b**。保留 **slot a** 上的 GrapheneOS 作为回退。

- 在安装了非官方镜像的情况下，**绝对不要**执行 \`fastboot flashing lock\`。手机可能无法启动，并且无法再次解锁。
- **绝对不要**执行 \`fastboot -w\`（会清除 userdata）。
- **绝对不要**写入 slot a（\`boot_a\`、\`init_boot_a\`、\`vendor_boot_a\`、\`dtbo_a\`，以及 slot a 的 bootloader/radio）。
- 没有备份时不要改写 \`devinfo\`。
- 解锁引导加载程序会清除手机数据。请先备份。

### 1. 基础安装（v0.1.0-untested）

按照 [docs/README-v0.1-base-install.md](docs/README-v0.1-base-install.md)（之前的 README，英文；日文版为 [docs/README-v0.1-base-install.ja.md](docs/README-v0.1-base-install.ja.md)）中的基础步骤，下载 v0.1.0-untested 的文件，用 \`SHA256SUMS\` 校验，然后使用 \`flash.sh\` / \`flash.ps1\`。这些脚本会写入未在运行的那个 slot；在已验证的手机上是 slot b。输入 YES 之前请确认脚本选择的 slot，只有是 slot b 时才继续。

\`\`\`sh
# （发布镜像尚未公开，见上）
zstd -d userdata.img.zst -o userdata.img
sha256sum -c SHA256SUMS
\`\`\`

目标 slot 的 bootloader 和 radio 来自官方 GrapheneOS 安装 zip，此处不进行再分发（见 SOURCES.md）。

### 2. 内核更新（v0.2.0）

\`\`\`sh
# （发布镜像尚未公开，见上）
sha256sum -c SHA256SUMS
\`\`\`

先在手机上安装模块（只做添加，旧的模块目录会保留）：

\`\`\`sh
sudo bash install-aoc-modules.sh modules-7.3.0-rc6-omamobile-erofs-decon-aoc+.tar.zst
\`\`\`

先保存当前的 \`boot_b\` 以便回滚，然后在 fastboot 中只写入 slot b：

\`\`\`
fastboot getvar current-slot
fastboot flash boot_b boot-decon-aoc.img
fastboot --set-active=b
fastboot reboot
\`\`\`

### 3. 从自己的设备提取固件

以**只读**方式挂载手机自身的 \`vendor_a\`，复制所需文件。以下为大致步骤（分区位置因设备而异，请用 \`lpdump\` 或 \`lsblk\` 确认）：

\`\`\`sh
sudo mount -o ro /dev/disk/by-partlabel/vendor_a /mnt/vendor_a
sudo install -d /usr/lib/firmware/updates/cirrus
sudo cp -a /mnt/vendor_a/firmware/*cs35l41* /usr/lib/firmware/updates/cirrus/
sudo umount /mnt/vendor_a
\`\`\`

AoC 固件 \`aoc.bin\` 同样从您自己的 vendor 镜像中提取。Wi-Fi/蓝牙固件也可以用 Omamobile 的 \`tools/extract-vendor-firmware\` 从您自己的 factory image 中提取。请不要把这些文件上传到任何地方。

### 4. 显示启动 drop-in

\`\`\`sh
sudo install -D -m644 config/denial.service.d/10-probe-dsi.conf /etc/systemd/system/denial.service.d/10-probe-dsi.conf
sudo systemctl daemon-reload
\`\`\`

shiba AoC 声卡的 UCM 和 WirePlumber 配置示例位于 \`config/audio/\`（来自 Omamobile，MIT）。

## Slot 重试

从未被标记为“启动成功”的 slot 每次启动都会减少一次重试机会，最终会回退到另一个 slot。本仓库之前的说明中描述了这一风险及应对方法。请不时检查 \`fastboot getvar slot-retry-count:b\`。

## 回到 GrapheneOS

在 fastboot 中执行 \`fastboot --set-active=a\`，然后 \`fastboot reboot\`。切换 slot 会清除 userdata。

## 许可证

Copyright (C) 2026 Kai (UltraAI)。参见 [LICENSE](LICENSE) 和 [SOURCES.md](SOURCES.md)。内核代码为 GPL-2.0；Omamobile 的音频配置文件为 MIT。

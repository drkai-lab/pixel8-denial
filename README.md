[English](README.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md)

# Denial Mobile on the Pixel 8 (shiba), built on Omamobile

**Status: boots and runs on real hardware (Pixel 8, slot b), with known limitations.**
This repository holds the scripts, kernel patches and configuration examples for running Denial Mobile (Arch Linux ARM) on the Google Pixel 8 (\`shiba\`, Tensor G3 \`zuma\`), plus notes on what has been verified on the device. The shiba DTB and device definition come from upstream pull requests that are not merged yet (Omamobile #1333 / linux-omamobile #389), pinned to fixed commits; the zuma AoC audio support comes from linux-omamobile PR #313.

## Verified on hardware

Tested on one SIM-free Pixel 8 with Denial Mobile installed on **slot b** and GrapheneOS kept on **slot a**.

- **Boot**: Denial Mobile (Arch Linux ARM) boots on slot b from an **EROFS** root filesystem.
- **Display**: native \`gs-decon\` DRM driver for the Shoreline panel at **1080×2400 @ 60 Hz** (the DRM card number varies per boot), with the \`panthor\` GPU (\`renderD128\`). This replaces the earlier simpledrm path.
- **Display start-up fix**: \`gs-decon\` leaves \`DSI-1\` as "unknown" until the connectors are probed. The drop-in [\`config/denial.service.d/10-probe-dsi.conf\`](config/denial.service.d/10-probe-dsi.conf) runs \`modetest -M gs-decon -c\` before \`deniald\` starts, so \`deniald\` picks the \`gs-decon\` card and \`renderD128\` (\`panthor\`). After this change there were no \`deniald\` crashes from 09:20 JST on 2026-12-22, and a reboot later that day brought the UI up on the first try with no failed units.
- **Audio**: the \`zuma\` AoC driver starts the audio DSP (\`Services : 94\`), and PipeWire + ALSA UCM + WirePlumber use the AoC sound card \`google,shiba-aoc-snd-card\`. With the CS35L41 speaker-protection DSP firmware extracted from the phone's own \`vendor_a\`, DSP1 started on both amplifiers (\`spi1.0\` and \`spi1.1\`) during a short, low-volume PipeWire test playback, and the earlier DSP firmware errors were gone.
- **Radios and input**: Wi-Fi, Bluetooth and the touchscreen work.
- **Dual-slot safety**: GrapheneOS on slot a was left untouched and remains the way back.
- **Daily-driver adjustments (2026-12-22 to 23)**: SekaiPop shell adapted to the 540x1200 logical size, squeekboard on-screen keyboard with a dock toggle, power tuning (180 s screen-off, brightness and CPU caps), denial upgraded to 0.7.6, a polkit rule stopping DesktopView's power button from shutting the phone down, keyboard haptics via the CS40L26A vibrator, Wi-Fi/IP location via geoclue, and a repaired voice-call audio path. Details and config examples: [docs/progress-2026-12-23.md](docs/progress-2026-12-23.md).
- **Modem**: with backups taken first, the upstream `modem-s4-cpif` device-tree overlay was applied inside `vendor_kernel_boot_b` (slot a untouched) and the modem reached **CP ONLINE** with NV provisioning verified. No SIM was inserted, so registration, data and calls are not verified yet.
- **Later additions (2026-12-23)**: on-demand IME for English/Japanese/Simplified/Traditional/Indonesian (fcitx5 must not run resident; see `scripts/ime/`), DesktopView fixes (workspaces off, window frames, swipe-to-close), satellite GNSS seeing GPS/BeiDou indoors (no fix yet), camera ultra-wide sensor chip ID read (`imx386` 0x0386, capture still impossible), boot messages on screen (tab-separated `console=tty0`), a second power-tuning round, and SSH over Tailscale. To reproduce the whole setup on another Pixel 8, follow [docs/reproduce.md](docs/reproduce.md).

## Known limitations

- **Mobile network not verified yet**: the modem boots to CP ONLINE, but SIM registration, data, SMS, calls and VoLTE have not been tested (no SIM inserted; Japanese carrier IMS behaviour unknown, SIM PIN must be off, emergency calls unsupported). The modem also does not auto-start on boot yet.
- **Proprietary firmware is not included**: AoC, CS35L41 speaker, CS40L26A haptics and Wi-Fi/Bluetooth firmware are Google/vendor files and are not in this repository or in the releases. Extract them yourself from your own device (see below).
- Speaker listening test passed. Some adjustments are still in progress: whether input fields stay visible above the keyboard on denial 0.7.6, DesktopView returning to Mobile view showing a white screen (denial 0.7.6 shell bug, fixed upstream, not in the packaged release), and long standby drain measurement.
- Camera capture is not possible yet (sensor chip ID reads, but there is no zuma DCPHY variant upstream), satellite GNSS has no outdoor fix yet, and rotation does not work (accelerometer not visible to the OS). Modem and camera modules are manual-load and return to unloaded after reboot. Suspend is not usable: s2idle resumes but breaks Wi-Fi and the display, so it stays disabled.
- Slot retries: see "Slot retries" below.

## Kernel source

| Repository | Branch | Contents |
|---|---|---|
| [drkai-lab/linux-omamobile](https://github.com/drkai-lab/linux-omamobile/tree/pixel8-shiba-decon-aoc) | \`pixel8-shiba-decon-aoc\` | \`pixel8-erofs\` (\`d642e3b00\`) + 15 commits porting the zuma AoC core from PR #313 + gs-decon Shoreline 1080×2400 mode set + zuma playback prefill fix. Head \`df00588a3\`. |
| [drkai-lab/linux-omamobile](https://github.com/drkai-lab/linux-omamobile/tree/pixel8-erofs) | \`pixel8-erofs\` | Kernel \`00860bded\` plus the EROFS config fragment. |
| [drkai-lab/omamobile](https://github.com/drkai-lab/omamobile/tree/pixel8-shiba) | \`pixel8-shiba\` | Local build branch for the shiba device files. |

Kernel patches in this repository (\`patches/kernel/\`): the 17 commits above as \`git format-patch\` files. The release also has the gs-decon patch and the combined AoC patch.

## Releases

| Release | Contents |
|---|---|
| v0.2.0 | Kernel update: \`boot-decon-aoc.img\` (kernel \`7.3.0-rc6-omamobile-erofs-decon-aoc+\`), matching modules, kernel config, kernel patches, module install script, \`SHA256SUMS\`. |
| v0.1.0-untested | Base flash set: \`boot.img\`, \`init_boot.img\`, \`vendor_boot.img\`, \`vendor_kernel_boot.img\`, \`dtbo.img\`, \`userdata.img.zst\`, \`SHA256SUMS\`. |

Release images are **not published yet**. The base image was built for the test phone and contains device-specific firmware and credentials, so it stays private; a public, reproducible image set is future work. The table above records what was verified on hardware.

## Safe installation

Only write **slot b**. Keep GrapheneOS on **slot a** as the way back.

- **Never** run \`fastboot flashing lock\` while non-stock images are installed. The phone can stop booting and can no longer be unlocked.
- **Never** run \`fastboot -w\` (it wipes userdata).
- **Never** write slot a (\`boot_a\`, \`init_boot_a\`, \`vendor_boot_a\`, \`dtbo_a\`, bootloader/radio of slot a).
- Do not rewrite \`devinfo\` without a backup.
- Unlocking the bootloader erases the phone. Back up first.

### 1. Base install (v0.1.0-untested)

Follow the base procedure in [docs/README-v0.1-base-install.md](docs/README-v0.1-base-install.md) (the previous README; Japanese: [docs/README-v0.1-base-install.ja.md](docs/README-v0.1-base-install.ja.md)): download the v0.1.0-untested assets, verify them with \`SHA256SUMS\`, and use \`flash.sh\` / \`flash.ps1\`. Those scripts write the inactive slot; on the tested phone that was slot b. Check the slot the script selects before typing YES, and only continue if it is slot b.

\`\`\`sh
# (release images are not published yet; see above)
zstd -d userdata.img.zst -o userdata.img
sha256sum -c SHA256SUMS
\`\`\`

The bootloader and radio for the target slot come from the official GrapheneOS install zip and are not redistributed here (see SOURCES.md).

### 2. Kernel update (v0.2.0)

\`\`\`sh
# (release images are not published yet; see above)
sha256sum -c SHA256SUMS
\`\`\`

Install the modules on the phone first (additive; older module directories are kept):

\`\`\`sh
sudo bash install-aoc-modules.sh modules-7.3.0-rc6-omamobile-erofs-decon-aoc+.tar.zst
\`\`\`

Keep a copy of the current \`boot_b\` so you can roll back, then, in fastboot, write only slot b:

\`\`\`
fastboot getvar current-slot
fastboot flash boot_b boot-decon-aoc.img
fastboot --set-active=b
fastboot reboot
\`\`\`

### 3. Firmware from your own device

Mount the phone's own \`vendor_a\` **read-only** and copy the files you need. Example outline (partition offsets differ per device; check with \`lpdump\` or \`lsblk\`):

\`\`\`sh
sudo mount -o ro /dev/disk/by-partlabel/vendor_a /mnt/vendor_a
sudo install -d /usr/lib/firmware/updates/cirrus
sudo cp -a /mnt/vendor_a/firmware/*cs35l41* /usr/lib/firmware/updates/cirrus/
sudo umount /mnt/vendor_a
\`\`\`

The AoC firmware \`aoc.bin\` is likewise taken from your own vendor image. Wi-Fi/Bluetooth firmware can also be extracted from your own factory image with Omamobile's \`tools/extract-vendor-firmware\`. Do not upload these files anywhere.

### 4. Display start-up drop-in

\`\`\`sh
sudo install -D -m644 config/denial.service.d/10-probe-dsi.conf /etc/systemd/system/denial.service.d/10-probe-dsi.conf
sudo systemctl daemon-reload
\`\`\`

The UCM and WirePlumber examples for the shiba AoC card are in \`config/audio/\` (from Omamobile, MIT).

## Slot retries

A slot that is never marked "boot successful" loses one retry on every boot and eventually falls back to the other slot. Earlier notes in this repository describe this risk and the mitigations. Check \`fastboot getvar slot-retry-count:b\` from time to time.

## Going back to GrapheneOS

In fastboot: \`fastboot --set-active=a\`, then \`fastboot reboot\`. Switching slots wipes userdata.

## License

Copyright (C) 2026 Kai (UltraAI). See [LICENSE](LICENSE) and [SOURCES.md](SOURCES.md). Kernel code is GPL-2.0; the Omamobile audio configuration files are MIT.

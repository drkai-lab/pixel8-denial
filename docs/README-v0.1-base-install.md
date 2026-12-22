# Running Denial Mobile on the Pixel 8 (shiba), built on Omamobile

Japanese version: [README.ja.md](README.ja.md)

**Status: tested on hardware in part.** Denial Mobile boots on a SIM-free Pixel 8 (slot b, with GrapheneOS kept on slot a). Wi-Fi works after adding the brcm firmware. Charging works with the charger fix below. The display runs through simpledrm and feels sluggish. Droidloom did not start on the original kernel because EROFS was disabled; an EROFS-enabled kernel has been built and flashed to boot_b, but it has not been verified yet.
The shiba DTB and device definition come from upstream PRs that are **not merged yet** (Omamobile #1333 / linux-omamobile #389), pinned to fixed commits.

## Our forks of the upstream projects

| Fork | Branch | Contents |
|---|---|---|
| [drkai-lab/omamobile](https://github.com/drkai-lab/omamobile/tree/pixel8-shiba) | `pixel8-shiba` | Local build branch (PR #1333 plus #1342 and #1343) with one local change to `device/shiba/device.conf`: `INITRAMFS_USB_RECOVERY=no` |
| [drkai-lab/linux-omamobile](https://github.com/drkai-lab/linux-omamobile/tree/pixel8-erofs) | `pixel8-erofs` | Kernel `00860bded` plus a config fragment that builds EROFS in, for Droidloom (see `pixel8-denial/README.md` in that branch) |

## Contents
- boot / init_boot / vendor_boot / vendor_kernel_boot / dtbo: generated with Omamobile's `bin/omamobile images` (device/shiba/device.conf from PR #1333)
  - Kernel: public package linux-omamobile 7.3.0-rc6-omamobile-g00860bdedea4 (the same kernel as husky / akita)
  - DTB: zuma-shiba.dtb from linux-omamobile PR #389 (c7e4b76d). Because pkg_mode is unconfirmed, /soc_compatible lists 4 candidates: B0/B1 × FOPLP/IPOP
  - dtbo: board id 0x40306 / rev 0x10000 (same as Google's zuma-shiba-mp.dts)
  - AVB: hash footer signed with the AOSP test key (boot 64 MiB / init_boot 8 MiB). Rollback index 1796428800, security patch 2026-12-05 (the PR's values)
  - If boot fails, the phone stops in the initramfs shell (INITRAMFS_USB_RECOVERY=no)
- userdata.img (Android sparse): rootfs from the official Denial image denial-mobile-2026.12.06 + modules of the kernel above + files from omamobile-device-shiba + **Mali GPU firmware** (arm/mali/arch*/mali_csffw.bin from linux-firmware, with the Arm license; required by panthor; added in the 2026-12-13 release update).
  The filesystem label is omamobile-root (on first boot the initramfs grows it to fill userdata).
  The Google apps add-on (droidloom-gapps) was removed because its distribution terms are unclear. Droidloom itself is kept.

## Requirements
- A **SIM-free (Google Store) Pixel 8**. Carrier models sometimes cannot be unlocked
- A USB-C cable that carries data, and fastboot on the PC (Android SDK Platform-Tools). On Windows, 7-Zip; on Linux, zstd and sha256sum
- **The factory image for your own device**, to extract the Wi-Fi/BT firmware (https://developers.google.com/android/images#shiba)
- The latest GrapheneOS install zip (to extract the bootloader and radio; see "Getting the firmware" below). It is not included in this repository or in the GitHub release

## 0. If you use GrapheneOS (important)
- GrapheneOS is normally used with the bootloader **re-locked**. Writing this set requires `fastboot flashing unlock`, and **that erases everything on the phone**. Back up photos, 2FA, Signal and so on first. Writing Denial also erases userdata.
- **Update GrapheneOS to the latest version first** (Settings → System → System update; it may take several updates).
  After the update, the slot that is running has switched. Denial is written to the "**inactive slot**", and the GrapheneOS on the running slot stays as the way back.
  flash.sh / flash.ps1 check the current slot and decide the target slot (a or b) themselves.
- Before writing the Denial images, the scripts bring the target slot's bootloader and radio to the **same version as the latest GrapheneOS** (the 2 files in firmware/, below).
  Google warns that Pixel 8 devices "may fail to boot if the bootloader on the inactive slot is old".
  If the versions do not match afterwards, the script stops before writing the boot images.
- If the currently running slot is marked unbootable, the script aborts (because a failure could leave no way back). This can only be disabled with `-Force` / `FORCE=1`, which is not recommended. If an old GrapheneOS remains on the target slot, it is overwritten (the running slot has the latest GrapheneOS and is the way back).
- Steps: GrapheneOS Settings → System → Developer options → turn on OEM unlocking (may need an internet connection)
  → power off → Power + Volume Down to enter fastboot → `fastboot flashing unlock` → confirm on the phone.
- **Never run `fastboot flashing lock`** (section 3).

## 1. Download and verify
Release: https://github.com/drkai-lab/pixel8-denial/releases/tag/v0.1.0-untested (private; download with `gh`)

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

### Getting the firmware (bootloader and radio)
Extract only 2 files from the official GrapheneOS install zip into a `firmware` folder, and verify the signature.
(Latest version as of 2026-12-14: 2026121000. The first line of `https://releases.grapheneos.org/shiba-stable` is the version number. If a newer version is out, BL_VER / RADIO_VER in the scripts and the firmware lines in SHA256SUMS must be updated too. This set assumes the version below.)

Windows (PowerShell; OpenSSH and tar are included in Windows):
```powershell
mkdir firmware; cd firmware
curl.exe -fO https://releases.grapheneos.org/shiba-install-2026121000.zip
curl.exe -fO https://releases.grapheneos.org/shiba-install-2026121000.zip.sig
curl.exe -fo allowed_signers https://grapheneos.org/allowed_signers
Start-Process -Wait -NoNewWindow -RedirectStandardInput shiba-install-2026121000.zip ssh-keygen -ArgumentList '-Y verify -f allowed_signers -I contact@grapheneos.org -n "factory images" -s shiba-install-2026121000.zip.sig'
# Must print: Good "factory images" signature for contact@grapheneos.org ...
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
SHA256SUMS has `firmware/…` lines, so these can be checked the same way as the images above (the flash scripts also check them before writing).
The authenticity of allowed_signers itself can be checked as described in the official GrapheneOS instructions (https://grapheneos.org/install/cli).

## 2. Flashing
The scripts (flash.sh / flash.ps1) check that the 8 files exist (6 images + 2 firmware files) and match their sha256, that exactly one fastboot device is connected, that product is shiba, and that it is unlocked.
They then check the current slot and choose the **inactive slot `<t>`** as the target (a if running from b; b if running from a and b is not unbootable).
They show the target and the bootloader/radio versions, and only continue if you type **YES**. If any command fails or a version does not match, they stop there and show how to recover.
Linux/macOS: `./flash.sh`. Windows: `powershell -ExecutionPolicy Bypass -File .\flash.ps1`. The commands are the same as these:
```
fastboot flash --slot=<t> bootloader firmware/bootloader-shiba-ripcurrent-17.0-16433839.img
fastboot --set-active=<t>
fastboot reboot-bootloader
(check that version-bootloader is ripcurrent-17.0-16433839)
fastboot flash --slot=<t> radio firmware/radio-shiba-g5300i-260818-261007-b-16536936.img
fastboot reboot-bootloader
(check that version-baseband is g5300i-260818-261007-B-16536936)
fastboot flash boot_<t> boot.img
fastboot flash init_boot_<t> init_boot.img
fastboot flash vendor_boot_<t> vendor_boot.img
fastboot flash vendor_kernel_boot_<t> vendor_kernel_boot.img
fastboot flash dtbo_<t> dtbo.img
fastboot flash userdata userdata.img
fastboot --set-active=<t>
fastboot reboot
```
Nothing is written to vbmeta, devinfo, persist and so on. The bootloader and radio are written only to the target slot, in the same version as GrapheneOS (the running slot is not touched).

## 3. Never do this
- **Do not run `fastboot flashing lock` while non-stock / non-GrapheneOS images are installed.** This is the classic way to brick the phone: it will not boot and cannot be unlocked again.
  Only lock after restoring all slots with the GrapheneOS web installer or flash.android.com.
- Do not flash an older bootloader / radio by hand (the scripts only write the same version as the latest GrapheneOS) (anti-rollback).
- Do not use tools that rewrite devinfo (such as omamobile-bootctl) without care. See "Slot b success marking" below.

## 4. Slot b retries and the risk of a wipe (same kind of issue as Omamobile #125)
- The target slot is never marked "boot successful", so the ABL retry count (3) goes down by 1 on every boot.
  When it runs out, the phone falls back to the original slot (GrapheneOS), and **GrapheneOS wipes userdata, so Denial is lost**.
  The author of PR #1333 saw this wipe twice on their own Pixel 8.
- Mitigation (unverified): keep reboots few. From time to time enter fastboot, check `fastboot getvar slot-retry-count:b`, and if it has gone down, reset it to 3 with `fastboot --set-active=<target slot>`.

### Slot b success marking (prepared, not yet applied)
On shiba the A/B slot metadata is stored in the `devinfo` partition (version 3.19), in the same layout as Google's boot-control HAL (`devinfo_t`). The GPT attributes are not used.
Setting slot b's own "successful" bit (byte 0x35, bit 0x02) stops the retries. The prepared script `pixel8-slot-b-success` changes only that bit and leaves slot a's bytes, the GPT and every other partition alone, so `fastboot --set-active=a` still returns to GrapheneOS.
Risk: once slot b is marked successful, a broken slot b boot-loops on b instead of falling back to slot a. Recovery is to enter fastboot with Volume Down + Power.
This is not upstream behavior; upstream leaves the boot-success marker out until it has its own runbook.

## 5. Going back
- Quick way: in fastboot, `fastboot --set-active=<original slot>` → `fastboot reboot` (GrapheneOS boots, and userdata is wiped).
- Full return to GrapheneOS: reinstall with the web installer at https://grapheneos.org/install/web, and lock again at the end.
- Return to stock Android: flash the latest shiba build with https://flash.android.com.

## 6. After boot / known limitations
- **Google's proprietary firmware for Wi-Fi/BT/haptics and so on is not included.** Extract it from your own factory image with Omamobile's
  `tools/extract-vendor-firmware -d shiba -o fw <shiba factory zip>` (the tool from PR #1333; use the commit in docs/pins.txt).
  Only put **brcm/ (Wi-Fi) and the BT .hcd** into /usr/lib/firmware on the phone. **Do not install aoc.bin, sensors or the cirrus files**:
  if aoc.bin is present, omamobile-shiba-aoc tries to start the AoC at boot, but this set's kernel has no zuma AoC driver (linux-omamobile #313 is not merged),
  and a hang loses one boot attempt (one of slot B's 3 retries).
- **The GPU firmware is included** (Arm redistribution license; /usr/share/licenses/linux-firmware-mali/).
- **Audio (AoC)**: the AoC driver is not merged into the public kernel (linux-omamobile #313), so audio is not expected to work with this set.
- **Panel**: the PR's DTS reuses the 8 Pro hk3 driver "as the bootloader left it". Brightness and 120 Hz may not be supported. On the phone the display currently runs on simpledrm.
- **Battery**: the PR's DTS uses the 8 Pro's 4950 mAh value (the real battery is 4485 mAh). Charging is limited conservatively to 4.2 V / 1.485 A by the device tree.
- **Kernel and DTB mismatch**: the kernel is the public package (00860bde); the DTB is from PR #389 (based on a tree 91 commits later). It is not the same as the kernel the PR author ran on hardware.
- **GPU**: Mali-G715 (panthor). Whether EGL_ANDROID_native_fence_sync, which Denial needs, is exposed has not been checked.
- Calls, SMS, GNSS, sensors, camera and suspend do not work on the PR side either.

### Charging (fixed on the phone)
Charging was off because omamobile-device-shiba blacklists `max77759_charger` in `/usr/lib/modprobe.d/omamobile-max77759.conf`.
The fix follows omamobile-device-raven: an `/etc/modprobe.d/omamobile-max77759.conf` with the same name (which replaces the /usr/lib file) keeps `tcpci_maxim`, `gpio_max77759` and `nvmem_max77759` blacklisted but lets the charger load, and `/etc/modprobe.d/pixel8-denial-charger.conf` sets
`options max77759_charger default_ilim_ua=900000 temp_guard=1 guard_psy=max170xx_battery` and `softdep max77759_charger pre: max17042_battery`.
On a wall charger the phone charged at about +1.49 A. A PC USB port cannot keep up with the screen on, and the battery still drains slowly.

### Display scale
The default scale is 200%: `/etc/denial/outputs.conf` ends with `scale=DSI-1,2` and `scale=Unknown-1,2`.

### Droidloom
On the original kernel Droidloom fails with `mount: ... system-lower: unknown filesystem type 'erofs'`. The EROFS kernel is on the `pixel8-erofs` branch above.

## Changes on the phone after installation (not in the release images)
- userdata-v2: passwordless sudo for wheel, Wi-Fi/BT firmware, the SSH key, and a fix for 2,405 files under /etc, /usr and the modules that were owned by uid 1000.
- The charging and 200% scale settings above.
- `/usr/lib/modules/7.3.0-rc6-omamobile-erofs` for the EROFS kernel.

## Changelog
- v0.1.0-untested update (2026-12-13, tag unchanged): fixes found in review. Added Mali firmware to userdata. Made flash.ps1 work on Windows PowerShell 5.1 (stderr handling, BOM). Added checks to flash.sh / flash.ps1 for file existence, a single device, and slot a. Added the AoC warning.

- 2026-12-14: generalized the target to "the inactive slot" (so a can be written even if a GrapheneOS OTA moved it to b). Added the step of writing the latest GrapheneOS (2026121000) bootloader and radio to the target slot and checking the versions before writing Denial. Added instructions for getting firmware/ and verifying its signature.

- 2026-12-15: Denial boots on hardware. Charging fix and 200% default scale. EROFS kernel for Droidloom built. Links to the fork branches added. README and LICENSE in English; the Japanese README is kept as README.ja.md.

## Reproducing the build
`scripts/build-all.sh` (a transcript of the commands used; not re-run end to end). The pinned commits are in docs/pins.txt and SOURCES.md.

## License
See LICENSE and SOURCES.md.

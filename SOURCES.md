# SOURCES / NOTICE

The images of release v0.1.0-untested combine the third-party works below.
Because they contain GPL binaries, the corresponding source can be obtained from the upstream projects listed here.

| Artifact | Version / commit | License | Source |
|---|---|---|---|
| Denial (deniald, denial-session, mobile shell, etc.) | 0.6.14-1 (official image denial-mobile-2026.12.06) | GPL-3.0-or-later | https://github.com/denialwm/denial |
| Droidloom (base, image, runtime) | version bundled with denial-mobile-2026.12.06 | GPL-3.0-or-later | https://github.com/denialwm/droidloom |
| mesa-denial, Arch Linux ARM packages, etc. | as of denial-mobile-2026.12.06 | each package's license | https://github.com/denialwm/denial , https://gitlab.freedesktop.org/mesa/mesa , https://github.com/archlinuxarm/PKGBUILDs |
| Official Denial image | denial-mobile-2026.12.06.zip (sha256 1df32991690296a087b768eefa43de86d39f7f921c34ef14196f2928a92c6666) | as above | https://packages.denialwm.org/images/denial-mobile-2026.12.06.zip |
| Omamobile (initramfs, boot image generation) + shiba device definition | derekross/omamobile PR #1333 head b368b58b0435952de9b1122338b0ad34056fb660 (carsaka/omamobile shiba-device-port, not merged). #1342 27a0ebcfa4f8f1c428e0d4d6d768ae13ea90aca6 and #1343 36a4bd717a0410a5ddbda78f219c0d10f89cd2cf were also merged into the build tree (no conflicts) but are not part of the images. Our fork branch with the local device.conf change: [drkai-lab/omamobile pixel8-shiba](https://github.com/drkai-lab/omamobile/tree/pixel8-shiba) | MIT | https://github.com/derekross/omamobile/pull/1333 , https://github.com/carsaka/omamobile/tree/b368b58b0435952de9b1122338b0ad34056fb660 |
| omamobile-device-shiba files (installed by packages/omamobile-device-shiba/install from PR #1333) | same as above | MIT | same as above |
| reboot-to binary | omamobile-device-husky 0.1.27-1 (pkgs.omamobile.org/development, sha256 fc9f12fb…). Source identical to shiba's src/reboot-to.c | MIT | https://github.com/derekross/omamobile |
| shiba DTB (zuma-shiba.dtb) | derekross/linux-omamobile PR #389 head c7e4b76d82f195c6e57fd1767a4fa4c4684596a9 (carsaka/linux-omamobile zuma-shiba-board-file, not merged, base omamobile@aadbf53d) | GPL-2.0-only | https://github.com/derekross/linux-omamobile/pull/389 , https://github.com/carsaka/linux-omamobile/tree/c7e4b76d82f195c6e57fd1767a4fa4c4684596a9 |
| linux-omamobile kernel (Image) and modules | 7.3.0rc6.r906.g00860bdedea4-1 (commit 00860bdedea46569f43602dd24fd1ca00ecb8e96), public package from pkgs.omamobile.org/development (sha256 b6bd624d…) | GPL-2.0-only | https://github.com/derekross/linux-omamobile/tree/00860bdedea46569f43602dd24fd1ca00ecb8e96 |
| EROFS-enabled rebuild of that kernel (7.3.0-rc6-omamobile-erofs, boot-erofs.img sha256 d7d5f8bb…703ea3; not in the release) | same source commit, config fragment kernel/configs/pixel8-erofs.config on our fork branch [drkai-lab/linux-omamobile pixel8-erofs](https://github.com/drkai-lab/linux-omamobile/tree/pixel8-erofs) | GPL-2.0-only | same as above |
| Mali CSF firmware (arm/mali/arch*/mali_csffw.bin, unmodified) | linux-firmware commit 7d1d3d659ed51dc821c846aefa2fff66e988dca2 (WHENCE: Redistributable). arch11.8 sha256 98ef32f4…, arch10.8 a27847ea… | Arm EULA (LICENCE.mali-csffw-vpu, included in userdata at /usr/share/licenses/linux-firmware-mali/) | https://gitlab.com/kernel-firmware/linux-firmware/-/tree/main/arm/mali |
| bootloader / radio (for the target slot; **not included in the repository or the release**; the user obtains them) | GrapheneOS shiba-install-2026121000.zip (sha256 ff5263a58ece53a60a08140115faa0cd3e1ad4a3fbcaadcfdf0a68ada8e5b7ee, .sig sha256 97b2d76229a45615002505c0e670d30940a5dba710b30a2431bb75f22c22b58e). Contents: bootloader-shiba-ripcurrent-17.0-16433839.img (sha256 af69c10df89df5d3138654ceb6c8e0ee0ace1f8e6c7230ee9fb0cf2f7b4f75d2), radio-shiba-g5300i-260818-261007-b-16536936.img (sha256 f8fff49e9bbee3bae84e070a996d8ddd127b511799f12e21c3542e40e2644c06). Signature: ssh-keygen -Y verify reported Good "factory images" signature for contact@grapheneos.org with ECDSA key SHA256:76bgcCAUVFSZK6VuQm/f1VyzoXGATL7R9ib+b8RIzDc (checked 2026-12-14) | Google Pixel firmware (distributed by GrapheneOS; redistribution terms not confirmed, so not distributed in this repository) | https://releases.grapheneos.org/shiba-install-2026121000.zip , https://releases.grapheneos.org/shiba-install-2026121000.zip.sig , public key https://grapheneos.org/allowed_signers |
| mkbootimg, mkdtboimg, avbtool, AOSP test key | versions pinned in Omamobile tools/toolchain.lock | Apache-2.0 | https://android.googlesource.com/platform/system/tools/mkbootimg , https://android.googlesource.com/platform/external/avb |

## About Google's proprietary software
- **Google's proprietary Pixel firmware (Wi-Fi/BT/audio/AoC/haptics, etc.) is not included.** (Arm's Mali GPU firmware is included from linux-firmware under Arm's license.) Users extract it from their own factory image.
- droidloom-gapps (Google apps derived from LiteGapps), which is part of the official Denial image, has been removed from the distributed userdata.img.

## Parts we made ourselves
flash.sh, flash.ps1, scripts/, patches/, README.md, README.ja.md, docs/: Copyright (C) 2026 Kai (UltraAI), GPL-3.0-or-later (see LICENSE).

#!/usr/bin/env bash
# Pixel 8 (shiba) 用セットの再現手順 (実際に使ったコマンドを書き起こしたもの。通しでは再実行していない)
# 必要: git curl zstd unzip android-sdk-libsparse-utils e2fsprogs clang lld make flex bison bc libssl-dev libelf-dev cpio lz4 python3 libarchive-tools
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd); W=$ROOT/work; mkdir -p $W/{pkgs,dl,toolchain}; cd $W
KREL=7.3.0-rc6-omamobile-g00860bdedea4
# 1. 固定ソース
[ -d linux ] || { git init -q linux; git -C linux fetch -q --depth 1 https://github.com/carsaka/linux-omamobile.git c7e4b76d82f195c6e57fd1767a4fa4c4684596a9; git -C linux checkout -q FETCH_HEAD; }
[ -d omamobile ] || { git clone -q https://github.com/derekross/omamobile.git omamobile; git -C omamobile fetch -q https://github.com/carsaka/omamobile.git b368b58b0435952de9b1122338b0ad34056fb660; git -C omamobile checkout -q b368b58b0435952de9b1122338b0ad34056fb660; git -C omamobile apply $ROOT/patches/omamobile-shiba-local.patch; }
# 2. ツール (Omamobile の toolchain.lock と同じ固定版)
fetch_b64() { mkdir -p toolchain/$(dirname "$1"); curl -sfL "$2" | base64 -d > toolchain/$1; echo "$3  toolchain/$1" | sha256sum -c -; }
fetch_b64 mkbootimg/mkbootimg.py 'https://android.googlesource.com/platform/system/tools/mkbootimg/+/4a27dd13adf9846e12d585d6fe99a375ebb58396/mkbootimg.py?format=TEXT' 37d84b3d162e0bc62e36c1f4e1c63c85ea0caa9f29be023eb2f8efe006ad948c
fetch_b64 mkbootimg/gki/generate_gki_certificate.py 'https://android.googlesource.com/platform/system/tools/mkbootimg/+/4a27dd13adf9846e12d585d6fe99a375ebb58396/gki/generate_gki_certificate.py?format=TEXT' 1bb1feec68a13da18d581aa2c631798f86f6bc10b55d587b2dd31446a0f8a203
fetch_b64 libufdt/utils/src/mkdtboimg.py 'https://android.googlesource.com/platform/system/libufdt/+/70c20864187df19f3e7d358ca8436f77d61a3f39/utils/src/mkdtboimg.py?format=TEXT' 81656c0e344ad2c9e7bdc6775015b38dec2bc2965d482e903fdb4dbd293110a6
fetch_b64 avb/avbtool.py 'https://android.googlesource.com/platform/external/avb/+/ba2dec4b035b0a3b61c5f8f8a74d86bcd450b1ee/avbtool.py?format=TEXT' 1aa6f2b462aa67aa3fdf488bee83ab517de8ad9d8228c7b45c35267ab2cf6781
fetch_b64 avb/test/data/testkey_rsa4096.pem 'https://android.googlesource.com/platform/external/avb/+/ba2dec4b035b0a3b61c5f8f8a74d86bcd450b1ee/test/data/testkey_rsa4096.pem?format=TEXT' 6a224754880a57ab9cbd308267cd157d94cf05a1c8cb851aec4090e045d24121
# 3. 公開パッケージと Denial 公式イメージ
P=https://pkgs.omamobile.org/development/aarch64
( cd pkgs; curl -sfLO $P/linux-omamobile-7.3.0rc6.r906.g00860bdedea4-1-aarch64.pkg.tar.zst; curl -sfLO $P/omamobile-device-husky-0.1.27-1-aarch64.pkg.tar.zst
  printf '%s\n' 'b6bd624d1bbe6db0d692a7d6159dd12cdeb2fbc7fbfc8ee3ab5fc34b3102ca5e  linux-omamobile-7.3.0rc6.r906.g00860bdedea4-1-aarch64.pkg.tar.zst' 'fc9f12fb7087932c0ea57e7c55df450dc25752665bd9d755ec67b1b940bd470a  omamobile-device-husky-0.1.27-1-aarch64.pkg.tar.zst' | sha256sum -c - )
( cd dl; [ -f denial-mobile-2026.12.06.zip ] || curl -sfLO https://packages.denialwm.org/images/denial-mobile-2026.12.06.zip
  echo "1df32991690296a087b768eefa43de86d39f7f921c34ef14196f2928a92c6666  denial-mobile-2026.12.06.zip" | sha256sum -c - )
# 4. shiba DTB だけを PR #389 のツリーからビルド (カーネル本体とモジュールは公開パッケージを流用)
( cd linux; make ARCH=arm64 LLVM=1 O=$W/kdtb defconfig >/dev/null; make ARCH=arm64 LLVM=1 O=$W/kdtb exynos/google/zuma-shiba.dtb )
rm -rf kout && mkdir -p kout/arch/arm64/boot/dts kout/include/config kout/pkg kout/scripts/dtc
bsdtar -xf pkgs/linux-omamobile-7.3.0rc6.r906.g00860bdedea4-1-aarch64.pkg.tar.zst -C kout/pkg
cp "$(find kout/pkg -name Image -o -name vmlinuz | head -1)" kout/arch/arm64/boot/Image; gzip -kf kout/arch/arm64/boot/Image
cp -a "$(find kout/pkg -type d -name dtbs | head -1)"/* kout/arch/arm64/boot/dts/
cp kdtb/arch/arm64/boot/dts/exynos/google/zuma-shiba.dtb kout/arch/arm64/boot/dts/exynos/google/
cp kdtb/scripts/dtc/dtc kout/scripts/dtc/
ln -sfn pkg/usr/lib/modules kout/modules-staging; echo $KREL > kout/include/config/kernel.release
echo "kernel: prebuilt linux-omamobile 7.3.0rc6.r906.g00860bdedea4-1; DTB from linux-omamobile#389 c7e4b76d" > kout/toolchain.txt
# 5. ブートイメージ (Omamobile の bin/omamobile、AVB テスト鍵フッター)
cat > omamobile/omamobile.local.conf <<EOF
DEVICE=shiba
KERNEL_OUT=$W/kout
WORK=$W/work
OMAMOBILE_TOOLCHAIN=$W/toolchain
MKBOOTIMG_DIR=$W/toolchain/mkbootimg
MKDTBOIMG=$W/toolchain/libufdt/utils/src/mkdtboimg.py
AVBTOOL=$W/toolchain/avb/avbtool.py
AVB_KEY=$W/toolchain/avb/test/data/testkey_rsa4096.pem
EOF
export PATH=/sbin:/usr/sbin:$PATH
( cd omamobile && bin/omamobile initramfs && bin/omamobile images )
# 6. shiba の端末ファイル (reboot-to は同一ソースの husky パッケージのバイナリ)
mkdir -p husky shibabuild; bsdtar -xf pkgs/omamobile-device-husky-0.1.27-1-aarch64.pkg.tar.zst -C husky usr/bin/reboot-to; cp husky/usr/bin/reboot-to shibabuild/
rm -rf shibastage; omamobile/packages/omamobile-device-shiba/install $W/shibastage $W/shibabuild
# 7. userdata: Denial 公式 + モジュール + shiba ファイル、droidloom-gapps 除去
( cd dl; unzip -oq denial-mobile-2026.12.06.zip denial-mobile-2026.12.06/userdata.img )
simg2img dl/denial-mobile-2026.12.06/userdata.img root.raw
mkdir -p mnt; sudo mount -o loop root.raw mnt
sudo cp -a kout/pkg/usr/lib/modules/$KREL mnt/usr/lib/modules/; sudo depmod -b mnt $KREL
sudo cp -a shibastage/usr shibastage/etc mnt/; sudo rm -f mnt/etc/pacman.d/omamobile-mirrorlist
sudo rm -rf mnt/usr/lib/droidloom/addons mnt/var/lib/pacman/local/droidloom-gapps-* mnt/usr/share/licenses/droidloom-gapps mnt/usr/share/doc/droidloom-gapps mnt/usr/share/libalpm/hooks/60-droidloom-gapps.hook
# Mali CSF ファームウェア (linux-firmware 7d1d3d65、Arm ライセンスを同梱)
LF=https://gitlab.com/kernel-firmware/linux-firmware/-/raw/7d1d3d659ed51dc821c846aefa2fff66e988dca2
for a in 10.8 10.10 10.12 11.8 12.8 13.8 14.8; do sudo mkdir -p mnt/usr/lib/firmware/arm/mali/arch$a; curl -sfL $LF/arm/mali/arch$a/mali_csffw.bin | sudo tee mnt/usr/lib/firmware/arm/mali/arch$a/mali_csffw.bin >/dev/null; done
sudo mkdir -p mnt/usr/share/licenses/linux-firmware-mali; curl -sfL $LF/LICENSES/LICENCE.mali-csffw-vpu | sudo tee mnt/usr/share/licenses/linux-firmware-mali/LICENCE.mali-csffw-vpu >/dev/null
sudo dd if=/dev/zero of=mnt/ZERO.fill bs=4M status=none || true; sudo rm -f mnt/ZERO.fill; sync; sudo umount mnt
e2label root.raw omamobile-root
mkdir -p $ROOT/flashset; img2simg root.raw $ROOT/flashset/userdata.img
for f in boot init_boot vendor_boot vendor_kernel_boot dtbo; do cp kout/images/$f.img $ROOT/flashset/; done
# 8. リリース用
cd $ROOT/flashset; zstd -T0 -10 -f userdata.img -o userdata.img.zst
sha256sum boot.img init_boot.img vendor_boot.img vendor_kernel_boot.img dtbo.img userdata.img userdata.img.zst > SHA256SUMS

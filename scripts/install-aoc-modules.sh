#!/bin/bash
# Additive-only install of modules for the decon-aoc kernel (does not touch older module dirs).
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
KR="7.3.0-rc6-omamobile-erofs-decon-aoc+"
SHA="8373931f1160a35f686aeea5a3b4d07e836e42bc8e8d3af891522200280e7e93"
tarball=${1:?usage: $0 modules.tar.zst}
echo "$SHA  $tarball" | sha256sum -c - || { echo "checksum mismatch; nothing installed"; exit 1; }
dst=/usr/lib/modules/$KR
[ -e "$dst" ] && { echo "$dst already exists; refusing"; exit 1; }
stage=$(mktemp -d /usr/lib/modules/.aoc-stage.XXXXXX); trap 'rm -rf "$stage"' EXIT
tar --zstd -C "$stage" -xf "$tarball"
[ -d "$stage/$KR/kernel" ] || { echo "unexpected tarball layout"; exit 1; }
n=$(find "$stage/$KR" -name '*.ko' | wc -l); [ "$n" -gt 1500 ] || { echo "only $n modules; refusing"; exit 1; }
chown -R root:root "$stage/$KR"; chmod 755 "$stage/$KR"
mv "$stage/$KR" "$dst"
depmod -a "$KR"
echo "installed $n modules in $dst"; ls -la /usr/lib/modules
for m in gsa gs201_aoc_sysmmu mailbox-wc aoc_core; do f=$(find "$dst" -name "$m.ko" | head -1); echo "$m: $(modinfo -F alias "$f" | grep -c zuma) zuma aliases"; done

#!/usr/bin/env bash
# Pixel 8 (shiba) 向け Denial Mobile + Omamobile カーネル 書き込みスクリプト (Linux / macOS)
# 実機未検証。README.ja.md を必ず先に読むこと。
# 書き込み先は「今 Android が動いていない方のスロット」(<t>)。今 b で動いていれば a に書く。
#   1. bootloader を <t> に (現在の b と同じ版) → set-active=<t> → reboot-bootloader → 版を確認
#   2. radio を <t> に → reboot-bootloader → 版を確認
#   3. boot/init_boot/vendor_boot/vendor_kernel_boot/dtbo を _<t> に、userdata → set-active=<t>
# 環境変数 FORCE=1 はスロット状態の確認だけを無効にする (非推奨)。
set -euo pipefail
cd "$(dirname "$0")"
PRODUCT=shiba
BL_VER=ripcurrent-17.0-16433839
RADIO_VER=g5300i-260818-261007-B-16536936
BL_IMG=firmware/bootloader-shiba-ripcurrent-17.0-16433839.img
RADIO_IMG=firmware/radio-shiba-g5300i-260818-261007-b-16536936.img
FILES="boot.img init_boot.img vendor_boot.img vendor_kernel_boot.img dtbo.img userdata.img $BL_IMG $RADIO_IMG"
WAIT_SEC=${WAIT_SEC:-120}

command -v fastboot >/dev/null || { echo "fastboot がありません (android platform-tools を入れてください)"; exit 1; }

echo "== ファイルとチェックサムの確認"
for f in $FILES; do
  [ -f "$f" ] || { echo "$f がありません (README.ja.md 参照)"; exit 1; }
  want=$(awk -v n="$f" '{x=$2; sub(/^\*/,"",x)} x==n {print tolower($1)}' SHA256SUMS | head -1)
  [ -n "$want" ] || { echo "SHA256SUMS に $f の行がありません"; exit 1; }
  got=$( (sha256sum "$f" 2>/dev/null || shasum -a 256 "$f") | awk '{print $1}')
  [ "$got" = "$want" ] || { echo "FAILED  $f (チェックサム不一致。ダウンロードをやり直してください)"; exit 1; }
  echo "OK      $f"
done

# fastboot は結果を stderr に出すので 2>&1 で受ける。値は "名前: 値" の行から取る
gv() { fastboot getvar "$1" 2>&1 | awk -v k="$1:" '{sub(/^\(bootloader\) */,"")} $1==k {v=$2} END {print v}'; }
ndev() { fastboot devices 2>/dev/null | grep -c 'fastboot' || true; }
lc() { printf '%s' "$1" | tr 'A-Z' 'a-z'; }
wait_dev() {
  local i=0
  while [ "$i" -lt "$WAIT_SEC" ]; do
    [ "$(ndev)" = 1 ] && return 0
    sleep 2; i=$((i+2))
  done
  return 1
}

n=$(ndev)
[ "$n" = 1 ] || { echo "fastboot の端末が 1 台ではありません (検出: $n 台)。端末を 1 台だけつないでください"; exit 1; }
prod=$(gv product)
[ "$prod" = "$PRODUCT" ] || { echo "接続端末が $PRODUCT ではありません: '$prod'"; exit 1; }
unl=$(gv unlocked)
[ "$unl" = "yes" ] || { echo "ブートローダーがアンロックされていません (unlocked: '$unl')"; exit 1; }
cur=$(gv current-slot)
case "$cur" in a) T=b ;; b) T=a ;; *) echo "現在スロットが読めません: '$cur'"; exit 1 ;; esac
uc=$(gv slot-unbootable:$cur)
ut=$(gv slot-unbootable:$T)
echo "現在のスロット: $cur (slot-unbootable:$cur=$uc) / 書き込み先: $T (slot-unbootable:$T=$ut)"
echo "現在の版: bootloader $(gv version-bootloader) / baseband $(gv version-baseband)"
if [ "${FORCE:-}" != 1 ]; then
  [ "$uc" != "yes" ] || { echo "中止: 今のスロット $cur が起動不能の印付きです。失敗したとき戻れません。"; exit 1; }
fi
echo
echo "スロット $cur の Android (GrapheneOS など) は残し、スロット $T に書き込みます:"
echo "  bootloader ($BL_VER) → radio ($RADIO_VER) → Denial のブートイメージ → userdata"
read -r -p "userdata (内部ストレージ) は全消去されます。スロット $T に書くなら YES と入力: " ans
[ "$ans" = "YES" ] || { echo "中止"; exit 1; }

back() { echo "元に戻すには: fastboot --set-active=$cur のあと fastboot reboot (スロット $cur の Android が起動。userdata は消えている場合あり)"; }
fb() { echo "> fastboot $*"; fastboot "$@" || { echo "失敗: fastboot $*"; back; exit 1; }; }
check_ver() { # $1 変数名 $2 期待値
  wait_dev || { echo "中止: 再起動後 ${WAIT_SEC} 秒以内に fastboot の端末が見つかりません。"; back; exit 1; }
  local v; v=$(gv "$1")
  if [ "$(lc "$v")" != "$(lc "$2")" ]; then
    echo "中止: $1 が '$v' で、期待した '$2' ではありません。ブートイメージは書いていません。"; back; exit 1
  fi
  echo "OK $1 = $v"
}

fb flash --slot=$T bootloader "$BL_IMG"
fb --set-active=$T
fb reboot-bootloader
check_ver version-bootloader "$BL_VER"
fb flash --slot=$T radio "$RADIO_IMG"
fb reboot-bootloader
check_ver version-baseband "$RADIO_VER"
fb flash boot_$T boot.img
fb flash init_boot_$T init_boot.img
fb flash vendor_boot_$T vendor_boot.img
fb flash vendor_kernel_boot_$T vendor_kernel_boot.img
fb flash dtbo_$T dtbo.img
fb flash userdata userdata.img
fb --set-active=$T
echo "完了。'fastboot reboot' で起動します。"
echo "起動しない場合: fastboot に入り直して (電源+音量下) 'fastboot --set-active=$cur' → 'fastboot reboot' でスロット $cur の Android に戻ります。"
echo "絶対に 'fastboot flashing lock' はしないこと (文鎮化の恐れ)。"

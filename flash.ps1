# Pixel 8 (shiba) 向け Denial Mobile 書き込みスクリプト (Windows PowerShell 5.1 / 7)
# 実機未検証。README.ja.md を必ず先に読むこと。fastboot.exe (Android SDK Platform-Tools) が PATH にあること。
# 書き込み先は「今 Android が動いていない方のスロット」(<t>)。今 b で動いていれば a に書く。
#   1. bootloader を <t> に → set-active=<t> → reboot-bootloader → 版を確認
#   2. radio を <t> に → reboot-bootloader → 版を確認
#   3. boot/init_boot/vendor_boot/vendor_kernel_boot/dtbo を _<t> に、userdata → set-active=<t>
# -Force: スロット状態の確認だけを無効にする (非推奨)。
param([switch]$Force, [int]$WaitSec = 120)
$ErrorActionPreference = "Stop"
Set-Location -LiteralPath $PSScriptRoot
$Product = "shiba"
$BlVer = "ripcurrent-17.0-16433839"
$RadioVer = "g5300i-260818-261007-B-16536936"
$BlImg = "firmware/bootloader-shiba-ripcurrent-17.0-16433839.img"
$RadioImg = "firmware/radio-shiba-g5300i-260818-261007-b-16536936.img"
$Files = @("boot.img", "init_boot.img", "vendor_boot.img", "vendor_kernel_boot.img", "dtbo.img", "userdata.img", $BlImg, $RadioImg)

if (-not (Get-Command fastboot -ErrorAction SilentlyContinue)) { throw "fastboot が見つかりません (Platform-Tools を PATH に追加してください)" }

# Windows PowerShell 5.1 は $ErrorActionPreference="Stop" のとき、ネイティブコマンドの stderr を 2>&1 で受けると
# 最初の 1 行で例外になる。fastboot は結果を stderr に出すので、cmd.exe に 2>&1 を任せて stdout だけ受ける。
function Invoke-Fb([string]$FbArgs) {
  $out = & cmd.exe /c "fastboot $FbArgs 2>&1"
  $script:FbExit = $LASTEXITCODE
  return @($out | ForEach-Object { "$_" })
}
function Get-FbVar([string]$Name) {
  $text = (Invoke-Fb "getvar $Name") -join "`n"
  $m = [regex]::Match($text, "(?m)^(?:\(bootloader\)\s*)?" + [regex]::Escape($Name) + ":\s*(\S+)")
  if ($m.Success) { return $m.Groups[1].Value }
  return ""
}
function Get-DevCount { return @(Invoke-Fb "devices" | Where-Object { $_ -match "^\S+\s+fastboot" }).Count }

Write-Host "== ファイルとチェックサムの確認"
$sums = @{}
foreach ($line in Get-Content -LiteralPath SHA256SUMS) {
  $p = $line.Trim() -split "\s+", 2
  if ($p.Count -eq 2) { $sums[$p[1].TrimStart("*")] = $p[0].ToLower() }
}
$bad = 0
foreach ($n in $Files) {
  if (-not (Test-Path -LiteralPath $n)) { Write-Host "MISSING $n (README.ja.md 参照)"; $bad++; continue }
  if (-not $sums.ContainsKey($n)) { Write-Host "NOSUM   $n (SHA256SUMS に行がありません)"; $bad++; continue }
  $a = (Get-FileHash -Algorithm SHA256 -LiteralPath $n).Hash.ToLower()
  if ($a -eq $sums[$n]) { Write-Host "OK      $n" } else { Write-Host "FAILED  $n"; $bad++ }
}
if ($bad -gt 0) { throw "チェックサム不一致またはファイル不足" }

$nd = Get-DevCount
if ($nd -ne 1) { throw "fastboot の端末が 1 台ではありません (検出: $nd 台)。端末を 1 台だけつないでください" }
$prod = Get-FbVar "product"
if ($prod -ne $Product) { throw "接続端末が $Product ではありません: '$prod'" }
$unl = Get-FbVar "unlocked"
if ($unl -ne "yes") { throw "ブートローダーがアンロックされていません (unlocked: '$unl')" }
$cur = Get-FbVar "current-slot"
if ($cur -eq "a") { $T = "b" } elseif ($cur -eq "b") { $T = "a" } else { throw "現在スロットが読めません: '$cur'" }
$uc = Get-FbVar "slot-unbootable:$cur"
$ut = Get-FbVar "slot-unbootable:$T"
Write-Host "現在のスロット: $cur (slot-unbootable:$cur=$uc) / 書き込み先: $T (slot-unbootable:$T=$ut)"
Write-Host ("現在の版: bootloader {0} / baseband {1}" -f (Get-FbVar "version-bootloader"), (Get-FbVar "version-baseband"))
if (-not $Force) {
  if ($uc -eq "yes") { throw "中止: 今のスロット $cur が起動不能の印付きです。失敗したとき戻れません。" }
}
Write-Host ""
Write-Host "スロット $cur の Android (GrapheneOS など) は残し、スロット $T に書き込みます:"
Write-Host "  bootloader ($BlVer) → radio ($RadioVer) → Denial のブートイメージ → userdata"
$ans = Read-Host "userdata (内部ストレージ) は全消去されます。スロット $T に書くなら YES と入力"
if ($ans -cne "YES") { Write-Host "中止"; exit 1 }

$Back = "元に戻すには: fastboot --set-active=$cur のあと fastboot reboot (スロット $cur の Android が起動。userdata は消えている場合あり)"
function Run-Fb([string]$FbArgs) {
  Write-Host "> fastboot $FbArgs"
  $lines = Invoke-Fb $FbArgs
  $lines | ForEach-Object { Write-Host $_ }
  if ($script:FbExit -ne 0) { Write-Host $Back; throw "fastboot $FbArgs が失敗しました (exit $($script:FbExit))" }
}
function Assert-Ver([string]$Name, [string]$Want) {
  $deadline = (Get-Date).AddSeconds($WaitSec)
  while ((Get-DevCount) -ne 1) {
    if ((Get-Date) -gt $deadline) { Write-Host $Back; throw "中止: 再起動後 $WaitSec 秒以内に fastboot の端末が見つかりません。" }
    Start-Sleep -Seconds 2
  }
  $v = Get-FbVar $Name
  if ($v -ne $Want) { Write-Host $Back; throw "中止: $Name が '$v' で、期待した '$Want' ではありません。ブートイメージは書いていません。" }
  Write-Host "OK $Name = $v"
}

Run-Fb "flash --slot=$T bootloader $BlImg"
Run-Fb "--set-active=$T"
Run-Fb "reboot-bootloader"
Assert-Ver "version-bootloader" $BlVer
Run-Fb "flash --slot=$T radio $RadioImg"
Run-Fb "reboot-bootloader"
Assert-Ver "version-baseband" $RadioVer
Run-Fb "flash boot_$T boot.img"
Run-Fb "flash init_boot_$T init_boot.img"
Run-Fb "flash vendor_boot_$T vendor_boot.img"
Run-Fb "flash vendor_kernel_boot_$T vendor_kernel_boot.img"
Run-Fb "flash dtbo_$T dtbo.img"
Run-Fb "flash userdata userdata.img"
Run-Fb "--set-active=$T"
Write-Host "完了。'fastboot reboot' で起動します。"
Write-Host "起動しない場合: fastboot に入り直して (電源+音量下) 'fastboot --set-active=$cur' → 'fastboot reboot' でスロット $cur の Android に戻ります。"
Write-Host "絶対に 'fastboot flashing lock' はしないこと (文鎮化の恐れ)。"

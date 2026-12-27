#!/bin/bash
# mkzip.sh -- build a flashable AnyKernel3 zip from an already-built kernel Image.
#
# Usage:   ./mkzip.sh            (defaults to x1s)
#          ./mkzip.sh -m x1s
#   Requires ./build.sh -m x1s to have produced out_x1s/arch/arm64/boot/Image.
#   Produces BakaSU_AK3_G980F_S20.zip in the repo root.
#
# Device gating: only AnyKernel's do.devicecheck against ro.product.device
# (the codename x1s/x1slte). No ro.product.model gate: recovery-time getprop
# for the model is unreliable. NOTE: the 4G/5G siblings G980F/G981B share the
# codename x1s, so check your exact model before flashing.
set -e
MODEL=x1s
FLAVOR=ksu
while getopts "m:f:" o; do case $o in
  m) MODEL=$OPTARG ;;
  f) FLAVOR=$OPTARG ;;
esac; done
ROOT="$(cd "$(dirname "$0")" && pwd)"

case "$MODEL" in
  x1s)   CODENAMES="x1s x1slte"; BDEV="Galaxy S20    SM-G980F"; BANNER="BakaSU  (Exynos 990)"; KSTR="Galaxy S20 4G (SM-G980F / Exynos 990)" ;;
  g985f) CODENAMES="y2s y2slte"; BDEV="Galaxy S20+   SM-G985F"; BANNER="BakaSU  (Exynos 990)"; KSTR="Galaxy S20+ 4G (SM-G985F / Exynos 990) - upstream boot-TESTED config (A/B diagnostic)" ;;
  *)     echo "Unknown model '$MODEL' (x1s|g985f)"; exit 1 ;;
esac
case "$MODEL" in
  x1s)   ZP="BakaSU" ;;
  g985f) ZP="G985F-BakaSU" ;;
esac
case "$FLAVOR" in
  ksu)    ZIP="${ZP}_AK3_G980F_S20.zip"; KLINE="Kernel: Samsung 4.19.87 + BakaSU manual hooks" ;;
  vanilla) ZIP="${ZP}_VANILLA_AK3_G980F_S20.zip"; KLINE="Kernel: Samsung 4.19.87 vanilla (DIAGNOSTIC, no KSU)" ;;
  *)      echo "Unknown flavor '$FLAVOR' (use ksu|vanilla)"; exit 1 ;;
esac

IMG="$ROOT/out_${MODEL}_${FLAVOR}/arch/arm64/boot/Image"
[ -f "$IMG" ] || { echo "Missing $IMG -- run ./build.sh -m $MODEL first."; exit 1; }
[ -f "$ROOT/anykernel/tools/ak3-core.sh" ] || { echo "Missing anykernel/ framework."; exit 1; }

W="$ROOT/.mkzip_${MODEL}_${FLAVOR}"; rm -rf "$W"; mkdir -p "$W"
cp -a "$ROOT/anykernel/." "$W/"
cp "$IMG" "$W/Image"

{
  echo '### AnyKernel3 Ramdisk Mod Script'
  echo '## osm0sis @ xda-developers'
  echo ''
  echo 'properties() { '"'"''
  echo "kernel.string=$KLINE | $KSTR"
  echo 'do.devicecheck=1'; echo 'do.modules=0'; echo 'do.systemless=1'
  echo 'do.cleanup=1'; echo 'do.cleanuponabort=0'
  i=1; for cn in $CODENAMES; do echo "device.name${i}=${cn}"; i=$((i+1)); done
  while [ "$i" -le 5 ]; do echo "device.name${i}="; i=$((i+1)); done
  echo 'supported.versions=13'; echo 'supported.patchlevels='; echo 'supported.vendorpatchlevels='
  echo "'"'; } # end properties'
  echo ''
  echo 'boot_attributes() {'
  echo 'set_perm_recursive 0 0 755 644 $RAMDISK/*;'
  echo 'set_perm_recursive 0 0 750 750 $RAMDISK/init* $RAMDISK/sbin;'
  echo '} # end attributes'
  echo ''
  echo 'BLOCK=/dev/block/by-name/boot;'; echo 'IS_SLOT_DEVICE=0;'
  echo 'RAMDISK_COMPRESSION=auto;'; echo 'PATCH_VBMETA_FLAG=auto;'
  echo ''
  echo '. tools/ak3-core.sh;'
  echo ''
  echo 'AKMODEL="$(getprop ro.product.model 2>/dev/null)";'
  echo ''
  echo 'ui_print " ";'
  echo 'ui_print "==================================================";'
  echo "ui_print \"   $BANNER\";"
  echo "ui_print \"   $BDEV\";"
  echo "ui_print \"   $KLINE\";"
  if [ "$FLAVOR" = "ksu" ]; then
    echo 'ui_print "   Modules: unsigned / vermagic-mismatch accepted";'
  else
    echo 'ui_print "   Modules: stock module policy";'
  fi
  echo 'ui_print "   Detected model: ${AKMODEL:-(unreadable in recovery)}";'
  echo 'ui_print "==================================================";'
  echo 'ui_print " ";'
  echo ''
  echo 'dump_boot;'; echo 'write_boot;'
} > "$W/anykernel.sh"

sh -n "$W/anykernel.sh" || { echo "generated anykernel.sh has a syntax error"; exit 1; }
rm -f "$ROOT/$ZIP"
( cd "$W" && zip -qr9 "$ROOT/$ZIP" . -x '.git*' )
rm -rf "$W"
echo ">> $ZIP  ($(stat -c%s "$ROOT/$ZIP") bytes; Image $(stat -c%s "$IMG"))"
echo ">> device.name = $CODENAMES   (codename check only; verify your model before flashing)"

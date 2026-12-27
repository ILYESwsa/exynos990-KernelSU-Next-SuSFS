#!/bin/bash
# ============================================================================
#  BakaSU  —  Galaxy S20 4G (SM-G980F, Exynos 990 / universal9830)
#
#  Usage:   ./build.sh                       (x1s / SM-G980F, BakaSU + permissive modules)
#           ./build.sh -m x1s -f ksu         (same, explicit)
#           ./build.sh -m x1s -f vanilla     (DIAGNOSTIC: no ksu.config, stock config)
#
#  Config is layered:  arch/arm64/configs/exynos9830-x1slte_defconfig  (Samsung base)
#                    + arch/arm64/configs/ksu.config                    (BakaSU + permissive modules)
#  -f vanilla skips the ksu.config fragment entirely (CONFIG_KSU stays off;
#  the source hooks are all #ifdef CONFIG_KSU, so the kernel is effectively stock).
#  Flash the vanilla build to test whether the kernel BASE boots on your phone.
#
#  Toolchain: AOSP Clang r370808 (10.0.1) + GCC 4.9 (binutils 2.27).
#    Set CLANG_DIR / GCC_DIR, or place them at ../tc/clang10 and ../tc/gcc49.
#    >>> DO NOT use Clang 14+ : it miscompiles Exynos 990 early asm -> bootloop. <<<
# ============================================================================
set -e

MODEL=x1s
FLAVOR=ksu
while getopts "m:f:" o; do case $o in
  m) MODEL=$OPTARG ;;
  f) FLAVOR=$OPTARG ;;
esac; done
case "$MODEL" in
  x1s)   BASE=exynos9830-x1slte_defconfig ;;  # Galaxy S20 4G SM-G980F (our target)
  g985f) BASE=exynos9830-y2slte_defconfig ;;  # Galaxy S20+ 4G SM-G985F (upstream boot-TESTED config; A/B diagnostic)
  *)     echo "Unknown model '$MODEL' (x1s|g985f)"; exit 1 ;;
esac
case "$FLAVOR" in
  ksu|vanilla) ;;
  *) echo "Unknown flavor '$FLAVOR' (use ksu|vanilla)"; exit 1 ;;
esac

ROOT="$(cd "$(dirname "$0")" && pwd)"
CLANG_DIR="${CLANG_DIR:-$ROOT/../tc/clang10}"
GCC_DIR="${GCC_DIR:-$ROOT/../tc/gcc49}"
[ -x "$CLANG_DIR/bin/clang" ] || { echo "ERROR: clang not found at $CLANG_DIR — set CLANG_DIR"; exit 1; }
[ -x "$GCC_DIR/bin/aarch64-linux-android-ld" ] || { echo "ERROR: gcc 4.9 ld not found at $GCC_DIR — set GCC_DIR"; exit 1; }
export PATH="$CLANG_DIR/bin:$GCC_DIR/bin:$PATH"
export ARCH=arm64 LC_ALL=C
# Samsung Kconfig macros ($(PLATFORM_VERSION), $(SEC_BUILD_CONF_VENDOR_BUILD_OS)) REQUIRE these,
# or defconfig parsing fails with "syntax error" and drops subsystems (sdcardfs/mali/hall).
export PLATFORM_VERSION=13 ANDROID_MAJOR_VERSION=t SEC_BUILD_CONF_VENDOR_BUILD_OS=13

OUT="out_${MODEL}_${FLAVOR}"
HCF='-fcommon -Wno-error -Wno-deprecated-declarations -Wno-implicit-function-declaration'
KCF='-Wno-unknown-warning-option -fno-builtin-stpcpy -fno-builtin-strlcpy -Wno-error -Wno-strict-prototypes -Wno-old-style-definition -Wno-implicit-function-declaration -Wno-int-conversion -Wno-incompatible-pointer-types -Wno-unused-function -Wno-implicit-int -Wno-format'
COMMON="ARCH=arm64 O=$OUT CC=clang CROSS_COMPILE=aarch64-linux-android- CLANG_TRIPLE=aarch64-linux-gnu-"

cd "$ROOT"
echo ">> building $MODEL ($FLAVOR flavor, base=$BASE)  clang=$("$CLANG_DIR/bin/clang" --version | head -1)"
make $COMMON "KBUILD_HOSTCFLAGS=$HCF" "HOSTCFLAGS=$HCF" -j"$(nproc)" "$BASE"
if [ "$FLAVOR" = "ksu" ]; then
  cat arch/arm64/configs/ksu.config >> "$OUT/.config"
else
  # vanilla diagnostic: same base fixes, but every CONFIG_KSU line removed
  cat arch/arm64/configs/vanilla.config >> "$OUT/.config"
fi
make $COMMON "KBUILD_HOSTCFLAGS=$HCF" "HOSTCFLAGS=$HCF" -j"$(nproc)" olddefconfig
make $COMMON "KBUILD_HOSTCFLAGS=$HCF" "HOSTCFLAGS=$HCF" "KCFLAGS=$KCF" -j"$(nproc)" Image

IMG="$OUT/arch/arm64/boot/Image"
if [ -f "$IMG" ]; then
  echo ">> DONE: $IMG ($(stat -c%s "$IMG") bytes)"
  echo ">> Flash via AnyKernel3 zip (keeps your device's dtb/ramdisk) or repack your stock boot.img."
else
  echo ">> BUILD FAILED"; exit 1
fi

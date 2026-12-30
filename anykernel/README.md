# AnyKernel3 (vendored)

This directory is [osm0sis/AnyKernel3](https://github.com/osm0sis/AnyKernel3)
@ `1c9a500dd4aa8081952523126e97eb155aed941b`, vendored here so the flashable zip is reproducible from this
repository. It keeps its own license (see `LICENSE` in this directory).

The `anykernel.sh` ramdisk-mod script is intentionally **not** stored here: it is
generated per device by `../mkzip.sh`, which sets the `do.devicecheck` device-name
codenames for the selected model (x1s / x1slte). Everything else here
(`tools/`, `META-INF/`, `modules/`, `patch/`, `ramdisk/`) is the unmodified
AnyKernel3 framework.

Build a flashable from source:

    ./build.sh -m x1s      # produces out_x1s_ksu/arch/arm64/boot/Image
    ./mkzip.sh  -m x1s      # produces BakaSU_AK3_G980F_S20.zip

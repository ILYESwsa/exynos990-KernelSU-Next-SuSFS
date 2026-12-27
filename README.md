# exynos990-BakaSU — Galaxy S20 4G (SM-G980F)

**BakaSU** (a [tiann/KernelSU](https://github.com/tiann/KernelSU) downstream) for the
**Samsung Galaxy S20 4G (SM-G980F, codename `x1s`/`x1slte`, Exynos 990 / universal9830)**.

Built from the stock Samsung opensource kernel (Linux 4.19.87, One UI 5 / Android 13 drop)
— no custom ROM required. The kernel accepts **unsigned and vermagic/symbol-mismatched
modules**, so you can flash the kernel **alone** (no modules zip needed) and load any
LKM built against a stock S20 kernel.

## What's inside

| Piece | Detail |
|:--|:--|
| Kernel | Samsung SM-G985F opensource drop (universal9830, 4.19.87) + x1s DTS/defconfig |
| SU | [BakaSU](https://github.com/Baka-SU/BakaSU) `591cb528` as a git submodule, **manual-hook** mode (non-GKI 4.19) |
| Modules | Unsigned / mismatched-vermagic / mismatched-modversions accepted (`kernel/module.c` permissive patches + defconfig fragment) |
| Packaging | Vendored [AnyKernel3](https://github.com/osm0sis/AnyKernel3) → flashable zip (kernel only, keeps your dtb/ramdisk) |
| CI | GitHub Actions: builds the kernel and uploads the flashable AK3 zip + Image |

> Samsung security that blocks kernel root or LKMs (CONFIG_UH/RKP, DEFEX, FIVE, PROCA,
> KDP, SPU) is disabled in `arch/arm64/configs/ksu.config`.

## Build

```sh
# Toolchain: AOSP Clang r370808 (10.0.1) + GCC 4.9 (binutils 2.27).
# Place at ../tc/clang10 and ../tc/gcc49, or export CLANG_DIR / GCC_DIR.
# >>> DO NOT use Clang 14+ : it miscompiles Exynos 990 early asm -> bootloop. <<<
./build.sh -m x1s        # -> out_x1s/arch/arm64/boot/Image
./mkzip.sh -m x1s        # -> BakaSU_AK3_G980F_S20.zip
```

Or just push to `main` / run the [GitHub Actions workflow](.github/workflows/build.yml) —
it downloads the pinned toolchains itself, builds, and publishes the flashable zip as an
artifact.

Config is layered: `arch/arm64/configs/exynos9830-x1slte_defconfig` (Samsung base) +
`arch/arm64/configs/ksu.config` (BakaSU + permissive modules + Samsung-security-off).

## Flash

1. Grab `BakaSU_AK3_G980F_S20.zip` from the Actions artifacts (or build it above).
2. Bootloader must be unlocked (trips KNOX). **Back up your stock boot image first.**
3. Flash the zip in TWRP / OrangeFox. It only replaces the kernel in your boot image —
   it keeps your device's own DTB and ramdisk (no modules, no ramdisk edits).
4. Install the [BakaSU manager APK](https://github.com/Baka-SU/BakaSU/releases) for
   root management.

> The flasher gates on `ro.product.device` (codename `x1s`/`x1slte`), **not** the model.
> The 5G sibling SM-G981B shares the codename `x1s` — this build is for the 4G SM-G980F
> only. Not for Snapdragon variants; Android 14+ is unsupported.

## Module-loading specifics

`kernel/module.c` is patched so that a module with a **mismatched vermagic** or a
**mismatched symbol CRC (CONFIG_MODVERSIONS)** loads with a kernel warning instead of
`-ENOEXEC`, and Samsung's `UH_LKM_BLOCK` gate is neutralized (also off in config).
`CONFIG_MODULE_SIG` stays off — unsigned modules are accepted. Combined with
`CONFIG_MODULE_FORCE_LOAD=y`, `modprobe` works without `--force` even for
cross-build/mismatched modules. You still cannot load a module built for a
completely different kernel ABI without matching exports — those may fail at
`resolve_symbol` for genuinely missing symbols.

## Manual hooks (for future rebases)

BakaSU manual-hook call sites in this tree (see `docs` of BakaSU for the reference):

- `fs/stat.c` — `newfstatat` pre-hook + `newfstat` post-hook (`ksu_handle_stat`, `ksu_handle_newfstat_ret`)
- `fs/exec.c` — `__do_execve_file` pre-hook + `out_ret` post-hook (`ksu_handle_execveat`, `ksu_handle_post_execveat`)
- `fs/open.c` — `do_faccessat` pre-hook (`ksu_handle_faccessat`)
- `kernel/reboot.c` — supercall channel (`ksu_handle_sys_reboot`)
- setuid / input / initrc hooks: automatic via LSM (`CONFIG_KSU_MANUAL_HOOK_AUTO_*`)

## Status

⚠️ **Experimental — the x1slte target was not boot-tested on hardware** (the upstream
repo this is derived from only boot-tested the S20+ / SM-G985F variant). Build-wise this
is the same proven tree, same toolchain and same packaging; the x1s defconfig + DTS come
from Samsung's SM-G980F opensource drop. **Back up your stock boot image before flashing.**

## Credits

- [Baka-SU](https://github.com/Baka-SU/BakaSU) (BakaSU; KernelSU downstream by weishu et al.)
- [enchantedglycerin/exynos990-KernelSU-Next-SuSFS](https://github.com/enchantedglycerin/exynos990-KernelSU-Next-SuSFS) — the non-GKI 4.19 integration patterns, toolchain pinning and AnyKernel3 packaging this repo builds on
- [osm0sis](https://github.com/osm0sis/AnyKernel3) (AnyKernel3)
- Samsung Open Source Release Center (kernel source)

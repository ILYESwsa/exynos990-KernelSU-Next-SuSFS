# exynos990-BakaSU — Galaxy S20 4G (SM-G980F)

**BakaSU + SuSFS v2.4.0 + NoMount v2.4.1** for the
**Samsung Galaxy S20 4G (SM-G980F, codename `x1s`/`x1slte`, Exynos 990 / universal9830)**.

Built from the stock Samsung opensource kernel (Linux 4.19.87, One UI 5 / Android 13 drop)
— no custom ROM required. The kernel accepts **unsigned and vermagic/symbol-mismatched
modules**, so you can flash the kernel **alone** (no modules zip needed) and load any
LKM built against a stock S20 kernel.

## Status — ✅ boot-tested on hardware (SM-G980F)

The full stack is **verified working on the device** (One UI 5 / Android 13):

- Boots; GPU (Mali-G77), display and touch all work
- No more *"internal problem with your device"* (Samsung security blocks disabled)
- **BakaSU root** — manager grants root
- **SuSFS v2.4.0** — the manager reports `v2.4.0` (real v2.4.0 kernel side, not the old 2.0.0 hybrid)
- **NoMount v2.4.1** — built-in; the NoMount module side auto-detects it
- **Unsigned / mismatched modules load** with a kernel warning instead of `-ENOEXEC`

| Branch | State |
|:--|:--|
| `susfs-2.4.0` | **current line** — SuSFS v2.4.0 + NoMount v2.4.1 + BakaSU `v1.0.0-13`; the kernel described here |
| `main` | legacy fallback — BakaSU + susfs v2.0.0-hybrid (the first boot-tested build, kept for A/B) |

> Unlocked bootloader required (trips KNOX), and **back up your stock boot image before
> flashing**. Android 14+ is unsupported.

## What's inside

| Piece | Detail |
|:--|:--|
| Kernel | Samsung SM-G985F opensource drop (universal9830, 4.19.87) + x1s DTS/defconfig |
| SU | [BakaSU](https://github.com/Baka-SU/BakaSU) `177b0144` (`v1.0.0-13`, latest main) as a git submodule, **manual-hook** mode (non-GKI 4.19) |
| Root hiding | [susfs4ksu](https://gitlab.com/simonpunk/susfs4ksu) **v2.4.0** kernel side, 4.19 port — see [SuSFS](#susfs-v240) |
| Path redirection | [NoMount](https://github.com/maxsteeel/nomount) **v2.4.1**, vendored built-in at `fs/nomount` (`CONFIG_NOMOUNT=y`) |
| Modules | Unsigned / mismatched-vermagic / mismatched-modversions accepted (`kernel/module.c` permissive patches + config fragment) |
| Packaging | Vendored [AnyKernel3](https://github.com/osm0sis/AnyKernel3) → flashable zip (kernel only, keeps your dtb/ramdisk) |
| CI | GitHub Actions: builds **x1slte only** — `ksu` flavor + `vanilla` diagnostic flavor — and publishes the flashable AK3 zips + `Image` |

> Samsung security that blocks kernel root or LKMs (CONFIG_UH/RKP, DEFEX, FIVE, PROCA,
> KDP, SPU) is disabled in `arch/arm64/configs/ksu.config`.

## Build

```sh
# Toolchain: AOSP Clang r370808 (10.0.1) + GCC 4.9 (binutils 2.27).
# Place at ../tc/clang10 and ../tc/gcc49, or export CLANG_DIR / GCC_DIR.
# >>> DO NOT use Clang 14+ : it miscompiles Exynos 990 early asm -> bootloop. <<<
./build.sh -m x1s -f ksu     # -> out_x1s_ksu/arch/arm64/boot/Image
./mkzip.sh -m x1s -f ksu     # -> BakaSU_AK3_G980F_S20.zip
# optional: -f vanilla = stock-config diagnostic flavor (no KSU / SuSFS / NoMount)
```

Or just push to `main` / `susfs-2.4.0`, or run the
[GitHub Actions workflow](.github/workflows/build.yml) manually — it downloads the pinned
toolchains itself, builds the x1slte kernel (both flavors) and publishes the flashable
zips as artifacts.

Config is layered: `arch/arm64/configs/exynos9830-x1slte_defconfig` (Samsung base) +
`arch/arm64/configs/ksu.config` (BakaSU + SuSFS + NoMount + permissive modules +
Samsung-security-off).

## Flash

1. Grab `BakaSU_AK3_G980F_S20.zip` from the Actions artifacts (or build it above).
2. Bootloader must be unlocked (trips KNOX). **Back up your stock boot image first.**
3. Flash the zip in TWRP / OrangeFox. It only replaces the kernel in your boot image —
   it keeps your device's own DTB and ramdisk (no modules, no ramdisk edits).
4. Install the [BakaSU manager APK](https://github.com/Baka-SU/BakaSU/releases)
   (v1.0.0 or newer) — root management **and** the SuSFS configuration UI live there.

> The flasher gates on `ro.product.device` (codename `x1s`/`x1slte`), **not** the model.
> The 5G sibling SM-G981B shares the codename `x1s` — this build is for the 4G SM-G980F
> only. Not for Snapdragon variants; Android 14+ is unsupported.

## SuSFS v2.4.0

The full susfs4ksu v2.4.0 kernel side, 3-way-merged onto the Samsung 4.19.87 tree (the
upstream patch targets GKI android12-5.10). Enabled options (`CONFIG_KSU_SUSFS_*`):

| Option | What it does |
|:--|:--|
| `SUS_PATH` | hide user-defined paths (and sub-paths) from system calls for targeted apps |
| `SUS_MOUNT` | hide KSU mounts from `/proc/*/mounts*`; assign fake `mnt_id`/`mnt_group_id` to defeat gap detection |
| `SUS_KSTAT` | spoof `stat()` results of user-defined files |
| `SUS_MAP` | hide mmapped real files from `/proc/<pid>/maps*` interfaces |
| `SPOOF_UNAME` | spoof `uname()` — show the stock kernel string to apps |
| `SPOOF_CMDLINE_OR_BOOTCONFIG` | spoof `/proc/cmdline` with a user-defined file |
| `OPEN_REDIRECT` | transparently redirect opens of one path to another |
| `PRIORITY_UID_FILTER` | let the per-uid sus path list take priority over the global one |
| `ENABLE_LOG` | susfs activity logging |

Everything is configured at runtime from the **BakaSU manager → SuSFS** screen (sus
paths, mounts, kstat overrides, uname/cmdline strings, per-app settings). Per-app
unmounting (the umount list) is handled by BakaSU's own `kernel_umount` feature, which
works together with susfs here.

Port notes for this 4.19 tree (vs upstream GKI 5.10): the sdcard fsnotify monitor uses
the 4.19 `handle_event` form instead of `handle_inode_event`; there is no
`STATX_MNT_ID`/`mnt_id` support on 4.19 (sus_mount fakes are used instead); `vfs_fstat`
is an inline on 4.19 so it is hooked via macro; symbol stripping
(`HIDE_KSU_SUSFS_SYMBOLS`) stays off, so ksu/susfs symbols are not removed from
`/proc/kallsyms`; SELinux-hide runs in BakaSU's automatic mode (susfs selinuxfs hooks
are not needed on top of it).

## NoMount v2.4.1

[maxsteeel/nomount](https://github.com/maxsteeel/nomount) tag `v2.4.1`, vendored at
`fs/nomount/` and built into the kernel (`CONFIG_NOMOUNT=y`): path redirection and
virtual-file injection **without mounting anything** — useful for systemless
modifications while keeping mount lists clean. The driver registers a key type as its
userspace ABI; the NoMount **module ZIP** (from its release page) auto-detects the
built-in driver, so nothing extra has to be flashed on top of this kernel. The
`vanilla` diagnostic flavor keeps `CONFIG_NOMOUNT` off to stay stock.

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

Susfs v2.4.0 hook sites live in 28 kernel files (`fs/`, `kernel/`, `drivers/`,
`security/selinux/`, `include/`), applied in susfs4ksu's manual-hook style and adapted
to 4.19 — `fs/susfs.c`, `include/linux/susfs.h`, `include/linux/susfs_def.h` are the
v2.4.0 core.

## Credits

- [Baka-SU](https://github.com/Baka-SU/BakaSU) (BakaSU; KernelSU downstream by weishu et al.)
- [simonpunk](https://gitlab.com/simonpunk/susfs4ksu) and the susfs4ksu team (SuSFS) — v2.4.0 source via [Ante0/susfs4ksu](https://github.com/Ante0/susfs4ksu)
- [maxsteeel](https://github.com/maxsteeel/nomount) (NoMount)
- [enchantedglycerin/exynos990-KernelSU-Next-SuSFS](https://github.com/enchantedglycerin/exynos990-KernelSU-Next-SuSFS) — the non-GKI 4.19 integration patterns, toolchain pinning and AnyKernel3 packaging this repo builds on
- [osm0sis](https://github.com/osm0sis/AnyKernel3) (AnyKernel3)
- Samsung Open Source Release Center (kernel source)

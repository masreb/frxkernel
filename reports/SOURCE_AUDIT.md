# FRX Universal Kernel — Deep Source Audit (`kernel_mt6893` / `chopin`)

- **Repository**: `https://github.com/seriaTvT/kernel_mt6893`
- **Base Branch / Commit**: `main` @ `bad4c12c509245c807837f9b1b909edc31d9c7af`
- **Local Development Branch**: `frx/universal-chopin`
- **Kernel Version (`Makefile`)**: `4.14.357-openela` (`Petit Gorille`)
- **Target Defconfig**: `arch/arm64/configs/chopin_defconfig`
- **Reference ROM Status**: `REFERENCE_ROM_REQUIRED` (`reference/aosp/` and `reference/hyperos/` are empty)

---

## 1. Build System, Scripts & Boot Image Layout

- **Upstream scripts**:
  - `build.sh`: legacy Hydrogen script targeting `agate` by default, using Proton Clang 15 (`LLVM=1 LLVM_IAS=1`) and `Image.gz` + `rio004/AnyKernel3`.
  - `scripts/build-chopin-family.sh`: current upstream CI script for `chopin` and `ares`. Supports `stock`, `bakasu`, and `susfs` modes plus optional `DROIDSPACES=true` (`arch/arm64/configs/droidspaces.config`). Pre-builds `security/selinux/ init/` then builds `Image.gz-dtb`.
  - `.github/workflows/chopin-ares-kernel.yml`: uses pinned AOSP Clang `r416183b` + LineageOS GCC 4.9 (`aarch64-linux-android-` and `arm-linux-androideabi-`) and uploads `Image.gz-dtb`, `.config`, `build-info.txt`.
- **DTB & Boot Image Format (`arch/arm64/boot/Makefile`, `chopin_defconfig`)**:
  - `CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE=y`
  - `CONFIG_BUILD_ARM64_APPENDED_DTB_IMAGE_NAMES="mediatek/mt6893"`
  - `arch/arm64/boot/dts/mediatek/chopin.dts` (includes `chopin-mt6891.dtsi`) and `mt6893.dts` (with chopin-specific `msdc1` disabled in commit `c82cf7254341`) are both in tree.
  - Note: `rio004/AnyKernel3` sets `do.devicecheck=0`, `flash_dtbo;`, and `patch_vbmeta_flag=auto` — all three violate `/root/pk.txt` §14 requirements and MUST NOT be used as-is.
- **Modules & Vermagic**:
  - `CONFIG_MODULES=y`, `CONFIG_MODVERSIONS=y`, `CONFIG_MODULE_SRCVERSION_ALL=y`, `CONFIG_LOCALVERSION=""`, `CONFIG_LOCALVERSION_AUTO=y`.
  - In resolved `chopin_defconfig`, **zero** drivers are built as `=m` (all enabled drivers are built-in `=y`). However, `CONFIG_LOCALVERSION_AUTO=y` appends `-g<hash>` / `-dirty` to `KERNELRELEASE`, which affects vermagic if any vendor ROM loads external `.ko` modules.

---

## 2. Existing Backports Already Present in Upstream `main`

From `git log` on `main` (`bad4c12c5092`):
- OpenELA updates merged up to `v4.14.357-openela` (`027883ebd459`).
- **eBPF**: Extensive backport (~Linux 5.8–5.10 era) including `btf.c`, `sysfs_btf.c`, `ringbuf.c`, `trampoline.c`, `bpf_inode_storage.c`, `bpf_iter.c`, fake uname bumped to `5.10.246` (`e930681220f7`), and `feat(arm64/bpf): backport JMP32 JIT support` (`72ab1e8378fd`).
- **Syscalls / Runtime**: `clone3()` + `P_PIDFD` waitid (`a0f235ba7a5f`), `close_range` clamp fix (`f1de22fba499`), private expedited sync-core `membarrier` (`0f7261a9a61b`).
- **MM / Net**: Multi-Gen LRU (`CONFIG_LRU_GEN=y`, runtime disabled `# CONFIG_LRU_GEN_ENABLED is not set`), TCP `BBRv2` (`CONFIG_TCP_CONG_BBR2=y`, `CONFIG_DEFAULT_BBR2=y`, `CONFIG_DEFAULT_FQ=y`).
- **MediaTek / Device Fixes**: MDP IOVA backpressure fixes (`9c9dedc3b4be`, `0d485fa4b25f`, `343d424a3636`), `aw8697_haptic` gain_scale/vmax persistence, `msdc1` disabled on `mt6893.dts`, `mi_thermald` cpu_limits decoupling (`3b2c21eea158`).
- **Root (opt-in only)**: ReSukiSU manual hooks (`c955c3b37aaa`), SUSFS v2.4.0 inline hooks (`4d59d3e91b`, `2d434fcd7c`, `efda138327`, `3f7c63ed8d`), and `scripts/prepare-bakasu.sh` + `scripts/configure-bakasu.sh` + `patches/bakasu-susfs-v2.4.0.patch`. Stock build leaves `CONFIG_KSU` disabled.

---

## 3. Android 17 Compatibility Audit (Source-Level)

### 3.1 Binder and IPC (`drivers/android/`, `include/uapi/linux/android/`)
- **Present**: `CONFIG_ANDROID_BINDER_IPC=y`, `CONFIG_ANDROID_BINDERFS=y`, `CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`, `dbitmap.h` (`7655a874c90c`), `BINDER_SET_CONTEXT_MGR_EXT`, `BINDER_ENABLE_ONEWAY_SPAM_DETECTION`, `BR_ONEWAY_SPAM_SUSPECT` (`af4a2bac2e6c`), 32-bit compat.
- **Missing / Gap**:
  - `include/uapi/linux/android/binder.h:277` explicitly states: `/* 14 and 15 are BINDER_FREEZE / BINDER_GET_FROZEN_INFO upstream (not here) */`.
  - `include/uapi/linux/android/binder.h:460` explicitly states: `/* _IO('r', 18) is BR_FROZEN_REPLY upstream (no freezer here) */`.
  - No `BINDER_GET_EXTENDED_ERROR` / `BINDER_FEATURE_*` feature negotiation.
  - **Assessment**: Android 13–17 frameworks increasingly rely on **Binder Freezer** (`BINDER_FREEZE` / `BINDER_GET_FROZEN_INFO` / `BR_FROZEN_REPLY`) for cached-app freezing (`ro.freeze.use_binder_freezer` / ActivityManager freezer). Backporting Binder Freezer is a high-value compatibility target (must carefully preserve HIDL/32-bit compat).

### 3.2 eBPF and Networking (`kernel/bpf/`, `arch/arm64/net/bpf_jit_comp.c`, `net/`)
- **Present in source & `.config`**:
  - `CONFIG_BPF=y`, `CONFIG_BPF_SYSCALL=y`, `CONFIG_CGROUP_BPF=y`, `CONFIG_BPF_JIT=y`, `CONFIG_BPF_JIT_ALWAYS_ON=y`, `CONFIG_BPF_EVENTS=y`.
  - `kernel/bpf/` includes `ringbuf.c`, `btf.c`, `sysfs_btf.c`, `bpf_inode_storage.c`, `bpf_local_storage.c`, `trampoline.c`, `bpf_iter.c`, `queue_stack_maps.c`.
  - `arch/arm64/net/bpf_jit_comp.c` supports `BPF_JMP32` (lines 554–634), `BPF_TAIL_CALL` (line 653), `BPF_XADD` (lines 762–764).
  - Netfilter/Traffic/Tethering: `CONFIG_NETFILTER_XT_MATCH_BPF=y`, `CONFIG_NET_CLS_BPF=y`, `CONFIG_NET_CLS_ACT=y`, `CONFIG_NET_SCH_INGRESS=y`, `CONFIG_XFRM_INTERFACE=y`, `CONFIG_INET_DIAG_DESTROY=y`, `CONFIG_WIREGUARD=y`.
- **Gaps / Items to Evaluate**:
  - `CONFIG_NET_ACT_BPF` is NOT set (`# CONFIG_NET_ACT_BPF is not set`) — Android `netd` / tethering offload TC classifiers/actions may want `NET_ACT_BPF=y`.
  - `CONFIG_BPF_STREAM_PARSER` is NOT set.
  - `CONFIG_DEBUG_INFO_BTF` is NOT set (`CONFIG_DEBUG_INFO` is off; `pahole` IS now installed on VPS if needed, though Android 17 GKI/AOSP bpfloader behavior with/without vmlinux BTF on 4.14 needs careful audit).
  - `CONFIG_BPF_UNPRIV_DEFAULT_OFF` is NOT set (`kernel.unprivileged_bpf_disabled` defaults to 0 unless set by init/sysctl).
  - Check Android 15–17 `bpfloader` / `NetBpfLoad` minimum kernel version & helper/map requirements (e.g. `BPF_PROG_TYPE_CGROUP_SOCK_ADDR`, `BPF_PROG_TYPE_CGROUP_SKB`, `BPF_PROG_TYPE_SOCKET_FILTER`, `BPF_PROG_TYPE_SCHED_CLS/ACT`, `BPF_FUNC_get_socket_uid`, `BPF_FUNC_get_netns_cookie`, `BPF_FUNC_sk_storage_get`, etc.). Note `e930681220f7` already sets BPF fake uname to `5.10.246`.

### 3.3 SELinux and Security (`security/selinux/`, `kernel/seccomp.c`)
- **Present**:
  - `CONFIG_SECURITY_SELINUX=y`, `CONFIG_SECURITY_SELINUX_DEVELOP=y`, `CONFIG_SECURITY_SELINUX_BOOTPARAM=n`, `CONFIG_SECURITY_SELINUX_DISABLE=n`, `CONFIG_SECURITY_SELINUX_CHECKREQPROT_VALUE=0`.
  - `POLICYDB_VERSION_MAX` = 31 (`POLICYDB_VERSION_INFINIBAND` in `security/selinux/include/security.h:46`).
  - Policy capabilities (`security/selinux/include/security.h:75-81`): `NETPEER`, `OPENPERM`, `EXTSOCKCLASS`, `ALWAYSNETWORK`, `CGROUPSECLABEL`, `NNP_NOSUID_TRANSITION` (6 total).
  - `CONFIG_SECCOMP=y`, `CONFIG_SECCOMP_FILTER=y`, `CONFIG_CC_STACKPROTECTOR_STRONG=y`, `CONFIG_RANDOMIZE_BASE=y`, `CONFIG_USERFAULTFD=y`.
- **Gaps / Items to Evaluate**:
  - Policy version 31 vs newer Android SELinux policycaps (`genfs_seclabel_symlinks` / `ioctl_skip_cloexec` / `userspace_initial_context` / `netlink_xperm` in newer Android versions, though Android userspace `libselinux` usually downgrades or checks `/sys/fs/selinux/policyvers` and `/sys/fs/selinux/policy_capabilities/`). Needs audit against Android 16–17 `system/sepolicy` requirements.
  - `CONFIG_FHANDLE=n` and `CONFIG_USER_NS=n` in baseline `chopin_defconfig` (enabled in `droidspaces.config` if container support is desired; note `USER_NS` has security surface considerations, whereas `FHANDLE` is useful for modern init/systemd/containers).

### 3.4 Memory & Android Runtime
- **Present**:
  - `memfd_create` syscall wired for both arm64 (`__NR_memfd_create 279`) and compat arm32 (`__NR_memfd_create 385`).
  - `CONFIG_ASHMEM=y`, `CONFIG_ION=y`, `CONFIG_MTK_ION=y` (required by MTK vendor blobs).
  - `CONFIG_PSI=y` (enabled by default, `# CONFIG_PSI_DEFAULT_DISABLED is not set`).
  - `CONFIG_MEMCG=y`, `CONFIG_MEMCG_SWAP=y`, `CONFIG_CGROUP_FREEZER=y`, `CONFIG_CGROUP_SCHED=y`, `CONFIG_CGROUP_CPUACCT=y`, `CONFIG_BLK_CGROUP=y`.
  - `CONFIG_ZRAM=y`, `CONFIG_ZRAM_WRITEBACK=y`, `CONFIG_CRYPTO_LZ4=y`, `CONFIG_CRYPTO_LZ4HC=y`, `CONFIG_CRYPTO_ZSTD=y` (note `zram_drv.c:48` default compressor is `"lzo"`, userspace overrides via `/sys/block/zram0/comp_algorithm`).
  - `CONFIG_COMPAT=y`, `CONFIG_COMPAT_VDSO=y`, 4KB page size.
- **Gaps / Items to Evaluate**:
  - `drivers/dma-buf/heaps/` is NOT present (kernel 4.14 uses `ION` + `dma-buf.c`, no `CONFIG_DMABUF_HEAPS` framework). Android 12+ userspace `libdmabufheap` falls back to `/dev/ion` if `/dev/dma_heap/` is absent, OR vendor HAL uses MTK ION directly.
  - `CONFIG_CGROUP_PIDS` is NOT set in baseline (enabled in `droidspaces.config`).
  - `CONFIG_LRU_GEN=y` is compiled in, `# CONFIG_LRU_GEN_ENABLED is not set` (kept runtime-disabled by default for stability unless validated).

---

## 4. Filesystems Audit (Source-Level)

### 4.1 EROFS (`fs/erofs/`)
- **Enabled in `.config`**: `CONFIG_EROFS_FS=y`, `CONFIG_EROFS_FS_ZIP=y`, `CONFIG_EROFS_FS_XATTR=y`, `CONFIG_EROFS_FS_POSIX_ACL=y`, `CONFIG_EROFS_FS_SECURITY=y`. (`CONFIG_EROFS_FS_PCPU_KTHREAD` is NOT set).
- **Source capabilities (`fs/erofs/erofs_fs.h`, `decompressor.c`, `internal.h`)**:
  - `EROFS_FEATURE_COMPAT_SB_CHKSUM` (`0x00000001`)
  - `EROFS_FEATURE_INCOMPAT_LZ4_0PADDING` (`0x00000001`)
  - `EROFS_FEATURE_INCOMPAT_COMPR_CFGS` / `BIG_PCLUSTER` (`0x00000002`), `Z_EROFS_PCLUSTER_MAX_SIZE = 1024 * 1024` (1 MiB).
  - **Compression decoder**: ONLY `Z_EROFS_COMPRESSION_LZ4 = 0` (`Z_EROFS_COMPRESSION_MAX`). Note: `LZ4HC` images use standard LZ4 decompression format and are supported by `Z_EROFS_COMPRESSION_LZ4`.
- **Missing EROFS features** (compared to modern `mkfs.erofs` / Linux 5.15–6.6):
  - **No LZMA** (`Z_EROFS_COMPRESSION_LZMA`)
  - **No ZSTD** (`Z_EROFS_COMPRESSION_ZSTD`)
  - **No `ztailpacking`** (`EROFS_FEATURE_INCOMPAT_ZTAILPACKING`), **no `fragments`** (`EROFS_FEATURE_INCOMPAT_FRAGMENTS`), **no `dedupe`**, **no `chunked_file` / `device_table`**, **no `xattr_prefix`**.
  - **Risk**: Modern Android 15–17 ROM builds (especially HyperOS/AOSP GSIs or `mkfs.erofs` with `-zlz4hc` + `--ztailpacking` or `-zstd` or `-zlzma`) will fail to mount if unsupported incompat flags are set in superblock!

### 4.2 F2FS (`fs/f2fs/`)
- **Enabled in `.config`**: `CONFIG_F2FS_FS=y`, `CONFIG_F2FS_STAT_FS=y`, `CONFIG_F2FS_FS_XATTR=y`, `CONFIG_F2FS_FS_POSIX_ACL=y`, `CONFIG_F2FS_FS_SECURITY=y`, `CONFIG_F2FS_FS_ENCRYPTION=y`, `CONFIG_UNICODE=y` (casefold), `CONFIG_FS_VERITY=y` (note `fs/f2fs/verity.c` exists).
- **Not enabled in `.config`**: `# CONFIG_F2FS_FS_COMPRESSION is not set` (source has `fs/f2fs/compress.c` supporting `F2FS_FS_LZO`, `F2FS_FS_LZ4`, `F2FS_FS_ZSTD`!). Enabling `CONFIG_F2FS_FS_COMPRESSION`, `F2FS_FS_LZ4`, `F2FS_FS_ZSTD` can be evaluated safely without altering userdata format unless mount options enable compression.

### 4.3 EXT4, DM, Crypto & Virtual FS
- **Enabled**: `CONFIG_EXT4_FS=y`, `CONFIG_EXT4_FS_ENCRYPTION=y`, `CONFIG_EXT4_FS_POSIX_ACL=y`, `CONFIG_EXT4_FS_SECURITY=y`, `CONFIG_QUOTA=y`, `CONFIG_FS_ENCRYPTION=y`, `CONFIG_FS_ENCRYPTION_INLINE_CRYPT=y`, `CONFIG_BLK_INLINE_ENCRYPTION=y`, `CONFIG_BLK_INLINE_ENCRYPTION_FALLBACK=y`, `CONFIG_FS_VERITY=y`, `CONFIG_FS_VERITY_BUILTIN_SIGNATURES=y`, `CONFIG_INCREMENTAL_FS=y`, `CONFIG_DM_CRYPT=y`, `CONFIG_DM_DEFAULT_KEY=y`, `CONFIG_DM_VERITY=y`, `CONFIG_DM_VERITY_FEC=y`, `CONFIG_DM_BOW=y`, `CONFIG_DM_SNAPSHOT=y`, `CONFIG_OVERLAY_FS=y`, `CONFIG_BLK_DEV_LOOP=y` (`MIN_COUNT=16`), `CONFIG_SDCARD_FS=y`.
- **Missing**: `CONFIG_DM_USER` does not exist in `drivers/md/Kconfig` (Virtual A/B userspace snapshots in Android 12+ can use `dm-user` or `snapuserd` via `dm-snapshot` / io_uring / ublk; `DM_SNAPSHOT` is present).

---

## 5. Hardware Compatibility & Battery <10% Black Screen Investigation

### 5.1 Hardware Drivers Enabled in `chopin_defconfig`
- **CPU / DVFS / Thermal**: `MTK_CPU_FREQ`, `UCLAMP_TASK`, `SCHED_TUNE`, `DEFAULT_USE_ENERGY_AWARE`, `MTK_SCHED_EAS_POWER_SUPPORT`, `MTK_SCHED_MULTI_GEARS`, `MTK_PTPOD`, `MTK_FPSGO_V3`, `MTK_EARA_THERMAL`.
- **GPU**: `MTK_GPU_SUPPORT=y`, `MTK_GPU_VERSION="mali valhall r32p1"`, `EXTRA_FIRMWARE="valhall-1691526.wa"`, `MTK_GPU_COMMON_DVFS_SUPPORT=y`.
- **Display & Backlight**: `CONFIG_DRM=y`, `CONFIG_DRM_MEDIATEK=y`, `CONFIG_DRM_PANEL_K10A_36_02_0A_DSC_VDO=y`, `CONFIG_DRM_PANEL_K10A_42_02_0B_DSC_VDO=y`, `CONFIG_LEDS_MTK_DISP=y`, `CONFIG_PWM_MTK_DISP=y`, `CONFIG_MI_ESD_CHECK=y`. Both `panel-k10a` drivers implement 60Hz, 90Hz, and 120Hz (`MODE_2_FPS = 120`), plus `leds-lm36273.c` I2C backlight/bias IC driver.
- **Touch / DT2W / Haptics / FP / Audio / Connectivity / USB / Charging**:
  - Touch: `TOUCHSCREEN_FOCALTECH`, `TOUCHSCREEN_NT36xxx_HOSTDL_SPI`, `TOUCHSCREEN_XIAOMI_TOUCHFEATURE`, `is_tp_doubleclick_enable()` (`drivers/input/touchscreen/double_click.c`).
  - Haptics: `INPUT_AW8697_HAPTIC=y` (with `gain_scale` fix).
  - Fingerprint: `MTK_FINGERPRINT_SELECT="GF3658"`.
  - Audio: `SND_SOC_MT6885_MT6359`, `SND_SOC_CS35L41_CHOPIN`.
  - Connectivity/Modem: `MTK_COMBO_CHIP_CONSYS_6893`, `MTK_COMBO_WIFI/BT/GPS`, `MTK_MD1_SUPPORT=25`, `MTK_ECCCI_C2K`.
  - USB/Charging: `USB_MTU3`, `USB_XHCI_MTK_SUSPEND`, `ARES_CHARGER`, `MT6360_PMU_CHARGER`, `BQ2597X_CHARGE_PUMP`, `FUEL_GAUGE_BQ27Z561`.

### 5.2 Battery <10% Black Screen Investigation
Audited `drivers/power/supply/mediatek/battery_ares/bq27z561_fg.c`, `drivers/misc/mediatek/pmic/mt6359p/v1/pmic_throttling_dlpt.c`, `drivers/misc/mediatek/include/mt-plat/mt6893/include/mach/mtk_pmic.h`, `drivers/misc/mediatek/thermal/mtk_cooler_backlight_cus.c`, `drivers/misc/mediatek/leds/leds-mtk-disp.c`, `drivers/gpu/drm/panel/leds-lm36273.c`, and `drivers/gpu/drm/panel/panel-k10a-*.c`:
1. **Fuel gauge (`bq27z561_fg.c`)**:
   - `chopin_defconfig` sets `CONFIG_MTK_DISABLE_GAUGE=y` and `CONFIG_FUEL_GAUGE_BQ27Z561=y`.
   - `bq27z561_fg.c:1337-1430` implements `shutdown_delay` with `SHUTDOWN_VOL = 3400` mV and `SHUTDOWN_DELAY_VOL = 3300` mV only when `val->intval == 0` (0% SOC), holding SOC at 1% until VBAT <= 3300 mV. It has **no** 10% cutoff or display blanking hook.
2. **PMIC low-battery / percent throttling (`pmic_throttling_dlpt.c`, `mtk_pmic.h`)**:
   - Because `CONFIG_MTK_DISABLE_GAUGE=y`, `mtk_pmic.h:40-42` defines `DISABLE_DLPT_FEATURE`.
   - `BAT_PERCENT_LINIT` is `15` (15%), `BAT_PERCENT_LINIT_EXT_LOW` is `20`, and `dlpt_psy_event` only invokes `BATTERY_PERCENT_PRIO_FLASHLIGHT` when `DISABLE_DLPT_FEATURE` is not defined (or registered listeners). **No display, DRM, or backlight driver registers for `register_low_battery_notify` or `register_battery_percent_notify`.**
   - `POWER_INT0_VOLT = 3400` mV, `POWER_INT1_VOLT = 3250` mV, `POWER_INT2_VOLT = 3100` mV, `POWER_UVLO_VOLT_LEVEL = 2600` mV — these are hardware-protection voltage throttling thresholds for CPU/GPU/MD/charger, not 10% SOC screen blanking.
3. **Display / Backlight (`leds-lm36273.c`, `panel-k10a-*.c`, `leds-mtk-disp.c`)**:
   - Checked `leds-lm36273.c`: `lm36273_brightness_set()` writes `LP36273_DISP_BB_LSB/MSB` and toggles `LP36273_DISP_BL_ENABLE`. No low-battery threshold exists in `leds-lm36273.c` or `panel-k10a-*.c`.
   - Checked `mtk_cooler_backlight_cus.c`: thermal cooling device `mtk-cl-backlight` caps max brightness thermally via `setMaxBrightness`, unrelated to low battery (<10%).
4. **Conclusion**: **No source-level 10% battery black-screen bug was found** in the audited kernel drivers. Per `pk.txt` §7 (*"Lakukan source-level fix hanya apabila ditemukan root cause yang dapat dibuktikan"*), no speculative/unproven modification should be made to battery protection or display drivers. (Note: if a <10% black screen occurs on specific ROMs, it may be userspace Battery Saver / AOD / thermal-engine / `lm36273` low-brightness dimming in `bl_level_remap` where `level=1` maps to `2/2047` -> checkable via `collect_runtime_diag.sh` on hardware).

---

## 6. Stage 2 Source Audit Addenda

1. **`CONFIG_ARM64_VHE=1` Kconfig bug (`arch/arm64/configs/chopin_defconfig:512`)**:
   - In upstream `main`, `CONFIG_ARM64_VHE=1` caused `warning: symbol value '1' invalid for ARM64_VHE` and silently disabled `CONFIG_ARM64_VHE` (`# CONFIG_ARM64_VHE is not set`).
   - Fixed on branch `frx/universal-chopin` (`1569dd2a3f3d`) to `CONFIG_ARM64_VHE=y` and exported as `/root/FRX_KERNEL/patches/0001-arm64-configs-chopin-fix-invalid-ARM64_VHE-1-value-t.patch`.
2. **Scoped BPF `newuname` override (`kernel/sys.c`, upstream commit `e930681220f7`)**:
   - Already present in upstream `main`: when `current->comm` starts with `bpfloader`, `netbpfload`, `netd`, or `uprobestats`, `newuname()` reports `"5.10.246"` to satisfy Android bpfloader version checks while keeping genuine `4.14.357` kernel release (`Makefile` and global `uname`) intact.
3. **`CONFIG_BPF_STREAM_PARSER` / `net/core/skmsg.c` incomplete backport**:
   - Enabling `CONFIG_BPF_STREAM_PARSER=y` selects `CONFIG_NET_SOCK_MSG`, triggering a compile error in `net/core/skmsg.c:493:25` (`use of undeclared identifier 'prot'` inside `sk_psock_init`). Upstream keeps `CONFIG_BPF_STREAM_PARSER` disabled; FRX keeps `# CONFIG_BPF_STREAM_PARSER is not set` in `configs/common.config` since Android `bpfloader`/`netd`/tethering do not use `BPF_STREAM_PARSER`.

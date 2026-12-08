# FRX Universal Kernel (`chopin`) — Changelog

## Release `4.14.357-openela-FRX-Universal`

### Base & Upstream Integration
- Built from `seriaTvT/kernel_mt6893` `main` (`bad4c12c5092`, Linux `4.14.357-openela`).
- Preserves existing upstream backports: ~5.10 eBPF + JMP32 JIT, `clone3()` + `P_PIDFD` waitid, sync-core `membarrier`, `close_range` clamp fix, TCP BBRv2 (default), MGLRU (built, runtime-disabled), MDP IOVA backpressure fixes, `aw8697` gain_scale/vmax fixes, `msdc1` disabled for `chopin`.

### FRX Engineering Changes
- **Fix**: Corrected invalid `CONFIG_ARM64_VHE=1` to `CONFIG_ARM64_VHE=y` in `arch/arm64/configs/chopin_defconfig` (commit `1569dd2a3f3d`, patch exported to `patches/0001-arm64-configs-chopin-fix-invalid-ARM64_VHE-1-value-t.patch`).
- **Config Profiles (`configs/common.config`, `aosp.config`, `hyperos.config`)**:
  - Set reproducible release branding `CONFIG_LOCALVERSION="-FRX-Universal"` with `CONFIG_LOCALVERSION_AUTO` disabled.
  - Enabled `CONFIG_EROFS_FS_PCPU_KTHREAD=y` for async per-CPU EROFS decompression.
  - Enabled F2FS compression (`CONFIG_F2FS_FS_COMPRESSION=y`, `LZO`, `LZ4`, `ZSTD`).
  - Enabled `CONFIG_FHANDLE=y`, `CONFIG_NET_ACT_BPF=y`, `CONFIG_BPF_UNPRIV_DEFAULT_OFF=y`, `CONFIG_NETFILTER_XT_MATCH_CGROUP=y`, `CONFIG_CGROUP_NET_PRIO=y`, `CONFIG_CGROUP_PIDS=y`, and IPv4/IPv6 NAT/MASQUERADE options.
  - Preserved SELinux enforcing (`CONFIG_SECURITY_SELINUX=y`, `DISABLE=n`, `BOOTPARAM=n`), `ION`, `MTK_ION`, `ASHMEM`, `PSI`, and all `chopin` hardware drivers.
- **Build & Packaging Infrastructure**:
  - Added `/root/FRX_KERNEL/scripts/build_kernel.sh` supporting `--profile {baseline|aosp|hyperos|universal}` and `--root`.
  - Packaged clean non-root `FRX-Universal-Chopin.zip` and optional BakaSU+SUSFS v2.4.0 `FRX-Universal-Chopin-Root.zip` using `osm0sis/AnyKernel3` with chopin-safe `anykernel.chopin.sh` (`do.devicecheck=1`, no dtbo/vbmeta/super modifications).
  - Added read-only device diagnostic script `/root/FRX_KERNEL/scripts/collect_runtime_diag.sh`.

# FRX Universal Kernel — Build Report (`chopin`)

- **Branch**: `frx/universal-chopin` (`1569dd2a3f3d373ffda2ea4e8b615a04368bc6b9`)
- **Upstream Base**: `main` (`bad4c12c509245c807837f9b1b909edc31d9c7af`, `4.14.357-openela`)
- **Toolchain**: Proton Clang 15 (`Proton clang version 15.0.0`, commit `7bb8553f14a4deef7703377dcac9de6a5ccad382`), `LLVM=1 LLVM_IAS=1`
- **Build Script**: `/root/FRX_KERNEL/scripts/build_kernel.sh`
- **AnyKernel3 Base**: `osm0sis/AnyKernel3` (`41f04bdb4ee30a44e429c2c1131d5e8bb32b15f1`) with chopin-safe `/root/FRX_KERNEL/scripts/anykernel.chopin.sh`

---

## 1. Profile Equivalence & Built Variants

Verified via `scripts/kconfig/merge_config.sh` + `olddefconfig` that:
- `aosp` (`common.config` + `aosp.config`) == `universal` (`common.config` + `aosp.config` + `hyperos.config`)
- `hyperos` (`common.config` + `hyperos.config`) == `universal`

Per `/root/pk.txt` §§8 and 16, a single universal clean binary (`FRX-Universal-Chopin.zip`) covers both AOSP and HyperOS profiles without duplicate builds, plus a separate optional root variant (`FRX-Universal-Chopin-Root.zip`).

| Variant | `kernel.release` | Duration | `Image` | `Image.gz` | `Image.gz-dtb` | ZIP Size | `CONFIG_KSU` |
|---|---|---|---|---|---|---|---|
| `baseline` | `4.14.357-openela-gbad4c12c5092` | `1177s` | 37,976,080 B | 14,438,646 B | 14,640,434 B | N/A | Off |
| `universal` | `4.14.357-openela-FRX-Universal` | `638s` | 37,999,616 B | 14,464,220 B | 14,666,008 B | 19,827,290 B (uncompressed contents) | Off |
| `universal-root` | `4.14.357-openela-FRX-Universal` | `887s` | 40,264,720 B | 15,337,837 B | 15,539,625 B | 20,700,925 B (uncompressed contents) | `y` (`SUSFS=y`, BakaSU `ed3c9830`) |

---

## 2. Build Issue Diagnosed & Resolved

During initial `universal` compilation, enabling `CONFIG_BPF_STREAM_PARSER=y` selected `CONFIG_NET_SOCK_MSG=y`, exposing an incomplete upstream backport in `/root/FRX_KERNEL/source/net/core/skmsg.c:493:25` (`use of undeclared identifier 'prot'`). Since Android `bpfloader`, `netd`, and tethering do not require `BPF_STREAM_PARSER`, it was set to `# CONFIG_BPF_STREAM_PARSER is not set` in `configs/common.config`, after which both `universal` and `universal-root` compiled and linked cleanly with exit code `0`.

---

## 3. Reproducible Build Commands

```bash
# Clean non-root Universal build
/root/FRX_KERNEL/scripts/build_kernel.sh --profile universal --jobs 4

# Optional Root (BakaSU + SUSFS v2.4.0) build
/root/FRX_KERNEL/scripts/build_kernel.sh --profile universal --root --jobs 4
```

---

## 4. Offline Validation Results (`/root/FRX_KERNEL/logs/offline_validation.log`)

- `file` verification on `Image`, `vmlinux`, `mt6893.dtb`: PASS (ARM64 boot executable 4K pages, ARM64 ELF, DTB v17 `201,788` bytes) for both `universal` and `universal-root`.
- `gzip -t` on `Image.gz`: PASS for all variants.
- `Image.gz-dtb` FDT magic `d00dfeed` at exact `Image.gz` offset: PASS (`14464220` for `universal`, `15337837` for `universal-root`).
- `.config` audit (40+ required symbols, SELinux enforcing, KSU off/on isolation): PASS.
- `System.map` symbol presence (`binder_ioctl`, `sys_bpf`, `erofs_fs_type`, `f2fs_fs_type`, `ext4_fs_type`, `psi_init`, `ion_device_create`, `lm36273_brightness_set`): PASS.
- `unzip -t` & `bash -n anykernel.sh` on both AnyKernel3 ZIPs: PASS.
- `ccache` stats after builds: `5,096 / 12,745` hits (`39.98%`), `0.2 GB / 10.0 GB` used.

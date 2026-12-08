# FRX Universal Kernel (`chopin`) — Compatibility Matrix

| Dimension | Status / Support | Notes |
|---|---|---|
| **Device** | `chopin` (POCO X3 GT / Redmi Note 10 Pro 5G) | `do.devicecheck=1` enforced in AnyKernel3 |
| **Android 15–17 AOSP** | Experimental Test Candidate (offline verified) | Requires physical boot & `bpfloader` verification; Binder Freezer (`BINDER_FREEZE`) absent (uses cgroup freezer); no `vmlinux` BTF / `DMABUF_HEAPS` |
| **HyperOS 3 / 4 (Android 15–17)** | Experimental Test Candidate (offline verified) | Preserves `ION`, `MTK_ION`, `ASHMEM`, `MTK_FPSGO_V3`, `MTK_EARA_THERMAL`, `XIAOMI_TOUCHFEATURE`, `MI_ESD_CHECK`, `SDCARD_FS`, Mali `r32p1` |
| **EROFS** | Uncompressed, `LZ4`, `LZ4HC`, `BIG_PCLUSTER` (<= 1 MiB), `XATTR`, `SECURITY`, `POSIX_ACL`, `PCPU_KTHREAD` | `LZMA`, `ZSTD`, `ztailpacking`, `fragments`, `dedupe` NOT supported on 4.14 |
| **F2FS** | `ENCRYPTION`, `INLINE_CRYPT`, `UNICODE` (casefold), `FS_VERITY`, `COMPRESSION` (`LZO`/`LZ4`/`ZSTD`), `SECURITY` | Host `mkfs.f2fs` format verified; target mount runtime-untested |
| **EXT4 / DM / Crypto** | `EXT4_FS_ENCRYPTION`, `QUOTA`, `FS_VERITY`, `INCFS`, `DM_CRYPT`, `DM_DEFAULT_KEY`, `DM_VERITY`, `DM_VERITY_FEC`, `DM_BOW`, `DM_SNAPSHOT`, `OVERLAY_FS` | `DM_USER` absent on 4.14 |
| **Root Variants** | Clean (`FRX-Universal-Chopin.zip`) & BakaSU+SUSFS v2.4.0 (`FRX-Universal-Chopin-Root.zip`) | Strictly separated; banking app compatibility untested |
| **Hardware Drivers** | Panel `k10a` (60/90/120Hz), `lm36273`, `bq27z561`, `ares_charger`, `GF3658`, `aw8697`, `cs35l41`, `consys_6893`, `MD1`, `USB_MTU3` | Preserved intact; no 10% battery black-screen kernel bug found |
| **Reference ROM Audit** | `REFERENCE_ROM_REQUIRED` | No `boot.img` / `.ko` / VINTF provided in `reference/` |

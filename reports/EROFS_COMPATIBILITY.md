# FRX Universal Kernel — EROFS, F2FS & Filesystem Compatibility (`chopin`)

- **Kernel Release**: `4.14.357-openela-FRX-Universal`
- **Source Audited**: `fs/erofs/`, `fs/f2fs/`, `fs/ext4/`, `fs/crypto/`, `fs/verity/`, `fs/incfs/`, `drivers/md/`
- **Host Verification Tooling**: `mkfs.erofs (erofs-utils) 1.9`, `mkfs.f2fs 1.16.0` (used strictly for offline image format / superblock flag analysis; **NOT** a target kernel mount test).

---

## 1. EROFS Source Audit (`fs/erofs/`)

Enabled options in `FRX-Universal`:
- `CONFIG_EROFS_FS=y`
- `CONFIG_EROFS_FS_ZIP=y`
- `CONFIG_EROFS_FS_XATTR=y`
- `CONFIG_EROFS_FS_POSIX_ACL=y`
- `CONFIG_EROFS_FS_SECURITY=y` (Android SELinux file labels supported)
- `CONFIG_EROFS_FS_PCPU_KTHREAD=y` (newly enabled in `configs/common.config` for async per-CPU decompression)

Source-verified superblock masks (`fs/erofs/erofs_fs.h`, `fs/erofs/super.c`, `fs/erofs/decompressor.c`):
- `EROFS_ALL_FEATURE_INCOMPAT`: `0x00000003` (`EROFS_FEATURE_INCOMPAT_LZ4_0PADDING | EROFS_FEATURE_INCOMPAT_COMPR_CFGS | EROFS_FEATURE_INCOMPAT_BIG_PCLUSTER`)
- `Z_EROFS_PCLUSTER_MAX_SIZE`: `1024 * 1024` (1 MiB)
- `Z_EROFS_ALL_COMPR_ALGS`: `0x0001` (only `Z_EROFS_COMPRESSION_LZ4 = 0`; `LZ4HC` images use standard LZ4 decoding and require no separate decoder config)
- `EROFS_FEATURE_COMPAT_SB_CHKSUM`: `0x00000001`

---

## 2. EROFS Compatibility Matrix (`mkfs.erofs 1.9` Superblock Analysis vs Kernel `4.14.357`)

| `mkfs.erofs` Options | `feature_compat` | `feature_incompat` | `available_compr_algs` (when `COMPR_CFGS`) | Target 4.14 Kernel Status | Reason (from `fs/erofs/`) |
|---|---|---|---|---|---|
| Uncompressed (default) | `0x00000003` | `0x00000000` | N/A | **Supported** | All incompat bits `0` |
| `-zlz4` | `0x00000003` | `0x00000001` | N/A (`lz4_max_distance`) | **Supported** | `LZ4_0PADDING` supported |
| `-zlz4hc` | `0x00000003` | `0x00000001` | N/A (`lz4_max_distance`) | **Supported** | LZ4HC produces standard LZ4 stream |
| `-zlz4hc -C 65536` | `0x00000003` | `0x00000003` | `0x0001` | **Supported** | `BIG_PCLUSTER` (<= 1 MiB) + LZ4 bit 0 |
| `-zlzma` | `0x00000003` | `0x00000003` | `0x0002` | **Unsupported (`-EINVAL`)** | `Z_EROFS_COMPRESSION_LZMA` not in `decompressor.c` |
| `-zzstd` | `0x00000003` | `0x00000003` | `0x0008` | **Unsupported (`-EINVAL`)** | `Z_EROFS_COMPRESSION_ZSTD` not in `decompressor.c` |
| `-zlz4hc -E ztailpacking` | `0x00000003` | `0x00000011` | N/A | **Unsupported (mount fail)** | Bit `0x10` not in `EROFS_ALL_FEATURE_INCOMPAT` |
| `-zlz4hc -E fragments` | `0x00000003` | `0x00000021` | N/A | **Unsupported (mount fail)** | Bit `0x20` not in `EROFS_ALL_FEATURE_INCOMPAT` |

> **Porting Guidance**: ROMs using EROFS dynamic partitions (`system`, `system_ext`, `product`, `vendor`) built with uncompressed, `-zlz4`, or `-zlz4hc` (including `-C` big pcluster up to 1 MiB, without `ztailpacking`/`fragments`/`dedupe`) are compatible at format level. Images built with `LZMA`, `ZSTD`, `ztailpacking`, or `fragments` will fail to mount on 4.14 without repacking or a full modern EROFS VFS backport (explicitly deferred to avoid 4.14 VFS/MM regressions).

---

## 3. F2FS, EXT4, Crypto & Device Mapper Support

- **F2FS (`fs/f2fs/`)**:
  - `CONFIG_F2FS_FS=y`, `CONFIG_F2FS_STAT_FS=y`, `CONFIG_F2FS_FS_XATTR=y`, `CONFIG_F2FS_FS_POSIX_ACL=y`, `CONFIG_F2FS_FS_SECURITY=y`, `CONFIG_F2FS_FS_ENCRYPTION=y`, `CONFIG_UNICODE=y` (casefold), `CONFIG_FS_VERITY=y`.
  - **Newly enabled in FRX `common.config`**: `CONFIG_F2FS_FS_COMPRESSION=y`, `CONFIG_F2FS_FS_LZO=y`, `CONFIG_F2FS_FS_LZ4=y`, `CONFIG_F2FS_FS_ZSTD=y` (upgraded to `zstd v1.5.2` in tree).
  - Verified host-side `mkfs.f2fs -f -O extra_attr,compression,casefold,verity,encrypt` succeeds with `mkfs.f2fs 1.16.0` (host format verification only; target userdata format untouched unless ROM fstab explicitly uses compression).
- **EXT4 & Virtual / Block / Crypto**:
  - `CONFIG_EXT4_FS=y`, `CONFIG_EXT4_FS_ENCRYPTION=y`, `CONFIG_EXT4_FS_POSIX_ACL=y`, `CONFIG_EXT4_FS_SECURITY=y`, `CONFIG_QUOTA=y`.
  - `CONFIG_FS_ENCRYPTION=y`, `CONFIG_FS_ENCRYPTION_INLINE_CRYPT=y`, `CONFIG_BLK_INLINE_ENCRYPTION=y`, `CONFIG_BLK_INLINE_ENCRYPTION_FALLBACK=y`, `CONFIG_SCSI_UFS_CRYPTO=y`.
  - `CONFIG_FS_VERITY=y`, `CONFIG_FS_VERITY_BUILTIN_SIGNATURES=y`, `CONFIG_INCREMENTAL_FS=y`.
  - `CONFIG_BLK_DEV_DM=y`, `CONFIG_DM_CRYPT=y`, `CONFIG_DM_DEFAULT_KEY=y`, `CONFIG_DM_VERITY=y`, `CONFIG_DM_VERITY_FEC=y`, `CONFIG_DM_BOW=y`, `CONFIG_DM_SNAPSHOT=y`, `CONFIG_OVERLAY_FS=y`, `CONFIG_BLK_DEV_LOOP=y` (`MIN_COUNT=16`), `CONFIG_SDCARD_FS=y`.
  - Note: `CONFIG_DM_USER` is not present in this 4.14 `drivers/md/Kconfig`.

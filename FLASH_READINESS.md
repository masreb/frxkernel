# FRX Universal Kernel (`chopin`) — Flash Readiness Statement

> [!WARNING]
> **CLASSIFICATION: EXPERIMENTAL TEST CANDIDATE (`TEST_CANDIDATE_READY` / `BUILD_SUCCESS_RUNTIME_NOT_RUN`)**
> **STATUS: `REFERENCE_ROM_REQUIRED` — NOT `VERIFIED_RUNTIME_COMPATIBLE`**

## Offline Verification Completed (VPS)
- Clean compilation and linking of `baseline`, `universal` (non-root), and `universal-root` (BakaSU `ed3c9830` + SUSFS v2.4.0) with Proton Clang 15 (`4.14.357-openela-FRX-Universal`).
- Verified `Image` (ARM64 boot executable), `Image.gz` (`gzip -t`), `mt6893.dtb` (DTB v17), `Image.gz-dtb` (FDT magic `d00dfeed` at exact offset), `vmlinux` (ARM64 ELF), `.config`, `System.map`, `Module.symvers`, AnyKernel3 ZIP integrity (`unzip -t`), and `anykernel.sh` syntax (`bash -n`).
- Verified AnyKernel3 installer enforces `do.devicecheck=1` for `chopin`, `PATCH_VBMETA_FLAG=0`, `split_boot; flash_boot;`, and does NOT flash `dtbo`, `vbmeta`, `super`, `userdata`, or firmware.

## Why This Is Still an Experimental Test Candidate
1. **No physical device boot test has been run yet** on `chopin` (VPS x86_64 environment cannot execute ARM64 MediaTek hardware boot).
2. **No reference ROM files** (`boot.img`, `dtbo.img`, `vendor_boot.img`, VINTF manifests) were present in `/root/FRX_KERNEL/reference/`.
3. **Boot image DTB layout**: `FRX-Universal-Chopin.zip` ships `Image.gz` so AnyKernel3 preserves the target ROM's existing DTB layout in `boot.img`. Standalone `Image.gz-dtb` is also provided in `/root/FRX_KERNEL/output/` if a specific ROM requires appended DTB.

## Before Flashing on Hardware
1. Back up your active `boot_a`/`boot_b` partition.
2. Flash `FRX-Universal-Chopin.zip` first (clean non-root) before trying `FRX-Universal-Chopin-Root.zip`.
3. Follow `/root/FRX_KERNEL/reports/RUNTIME_TEST_PLAN.md` and collect diagnostics using `/root/FRX_KERNEL/scripts/collect_runtime_diag.sh`.

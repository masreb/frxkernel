# FRX Universal Kernel — `chopin` (POCO X3 GT / Redmi Note 10 Pro 5G)

> **Status:** `EXPERIMENTAL TEST CANDIDATE` (`TEST_CANDIDATE_READY` / `BUILD_SUCCESS_RUNTIME_NOT_RUN` — `REFERENCE_ROM_REQUIRED`)
> Not yet tested on physical hardware; do not claim `VERIFIED_RUNTIME_COMPATIBLE` prior to device testing.

- **SoC / Platform**: MediaTek Dimensity 1100 (`MT6893`, ARM64)
- **Kernel Base**: Linux `4.14.357-openela-FRX-Universal` (from [`seriaTvT/kernel_mt6893`](https://github.com/seriaTvT/kernel_mt6893))
- **Toolchain**: Proton Clang 15 (`LLVM=1 LLVM_IAS=1`)
- **Targets**: Android 15–17 AOSP & HyperOS ports (single universal clean binary + optional BakaSU+SUSFS v2.4.0 root binary)

## Contents
- [Releases](https://github.com/masreb/frxkernel/releases): Pre-built `FRX-Universal-Chopin.zip` (clean non-root), `FRX-Universal-Chopin-Root.zip` (BakaSU + SUSFS v2.4.0), `Image.gz`, `Image.gz-dtb`, and `SHA256SUMS`.
- `configs/`: `common.config`, `aosp.config`, `hyperos.config`
- `patches/`: Local git patch series on top of upstream `main`
- `scripts/`: `build_kernel.sh`, `anykernel.chopin.sh` (`do.devicecheck=1` for `chopin`, `PATCH_VBMETA_FLAG=0`, boot-only), `collect_runtime_diag.sh` (read-only device diagnostic collector)
- `reports/`: Full audit, compatibility, ABI, security, build, and runtime test plan reports
- `FLASH_READINESS.md`, `COMPATIBILITY_MATRIX.md`, `CHANGELOG.md`, `BUILD_INFO.txt`, `SHA256SUMS`

## Reproducible Build
```bash
# Clean non-root Universal build
./scripts/build_kernel.sh --profile universal --jobs 4

# Optional Root (BakaSU + SUSFS v2.4.0)
./scripts/build_kernel.sh --profile universal --root --jobs 4
```

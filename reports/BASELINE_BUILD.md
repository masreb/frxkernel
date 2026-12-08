# FRX Universal Kernel — Baseline Build Report (`chopin`)

- **Status**: `BASELINE_BUILD_SUCCESS`
- **Source Commit**: `bad4c12c509245c807837f9b1b909edc31d9c7af` (`main` / `frx/universal-chopin`, unmodified)
- **Kernel Release**: `4.14.357-openela-gbad4c12c5092`
- **Defconfig**: `arch/arm64/configs/chopin_defconfig` (stock clean non-root; verified no `CONFIG_KSU` enabled)
- **Duration**: `1177s` (19m 37s, including `security/selinux/ init/` pre-build and full `Image.gz-dtb`)
- **Build Log**: `/root/FRX_KERNEL/logs/baseline_proton.log`

---

## 1. Toolchain Evaluation

Per `/root/pk.txt` §4, **Proton Clang 15** was evaluated first:
- **Repository**: `https://gitlab.com/LeCmnGend/proton-clang.git` (`-b clang-15`, commit `7bb8553f14a4deef7703377dcac9de6a5ccad382`)
- **Version**: `Proton clang version 15.0.0 (https://github.com/llvm/llvm-project f4037650e0c74454e12b4eabd94fec06d678505f)`
- **Make Flags**:
  `ARCH=arm64 CC="ccache clang" LLVM=1 LLVM_IAS=1 CROSS_COMPILE=aarch64-linux-gnu- CROSS_COMPILE_ARM32=arm-linux-gnueabi-`
- **Jobs**: `-j4` (safe on 4 vCPU / 7.7 GiB RAM / 0 swap; peak memory usage ~1.1 GiB)
- **Result**: Compiled and linked cleanly with zero fatal errors (exit code `0`). Minor non-fatal defconfig/DTC warnings observed in stock tree (`hxchipset/Kconfig`, `chopin_defconfig:512` `ARM64_VHE=1`, `mt6893.dts` `reg_format` / `avoid_default_addr_size`).

---

## 2. Generated Artifacts (`/root/FRX_KERNEL/output/baseline/`)

| Artifact | Size (bytes) | SHA256 | Verification |
|---|---|---|---|
| `Image` | 37,976,080 | `d113ec68f7275921a8bf796023f170dab61376f1f6fd338ce589f07ed06032e1` | `Linux kernel ARM64 boot executable Image, little-endian, 4K pages` |
| `Image.gz` | 14,438,646 | `116c30fe51089747d252ea58782b6e9b4418bdd825725b5bd5b698703dcf5c6f` | `gzip -t` PASS |
| `Image.gz-dtb` | 14,640,434 | `0507a568e826c6fda6e292bd8b3f554d3b76f777aea66b25d0732b4ff5d9bf96` | Exact `Image.gz` + `mt6893.dtb`, FDT magic `d00dfeed` at offset `14438646` PASS |
| `mt6893.dtb` | 201,788 | `9c1210746c6c2c3999f0e5a5f0b76bfc2fddca694ee8189ae2c32beca420c2d3` | `Device Tree Blob version 17` |
| `vmlinux` | 49,082,504 | `d1084f2f6e22d613e87fb1b2df5a5aec4b9499b3f8d1cc4d16a4c11e7c87244d` | `ELF 64-bit LSB pie executable, ARM aarch64, statically linked` |
| `System.map` | 6,359,280 | `1722d2da86ffd6210fb9e9772a068bc5b1a440e8184b3b45f27c3d0bb0323342` | Generated |
| `Module.symvers` | 660,000 | See `SHA256SUMS` | Generated (all enabled drivers built-in; 0 `=m` modules) |
| `baseline.config` | 153,523 | `b67648cb2f42af8e38ecd40d628b78291602b38c492a2c32da940093205522ee` | Resolved `.config` saved |
| `kernel.release` | 31 | `efb6c57d466c433524cf5a1cc1b1b97b982a7582d0896e90bb36913301dffa7d` | `4.14.357-openela-gbad4c12c5092` |
| `build-info.txt` | — | `01b3e5c390224e04a486032ba35799bddb69f324af54bcfff92d35408a06198f` | Build metadata |

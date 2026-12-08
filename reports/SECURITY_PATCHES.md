# FRX Universal Kernel — Security & Upstream Patch Audit (`chopin`)

- **Base Tree**: `seriaTvT/kernel_mt6893` (`4.14.357-openela` @ `bad4c12c509245c807837f9b1b909edc31d9c7af`)
- **Development Branch**: `frx/universal-chopin` (`1569dd2a3f3d373ffda2ea4e8b615a04368bc6b9`)

---

## 1. Upstream OpenELA & Security Fixes Already Present

Audited `git log` up to `v4.14.357-openela` (`027883ebd459`) and MediaTek vendor fixes:
- **OpenELA 4.14.357 LTS**: Merged through `v4.14.357-openela`, bringing upstream Linux 4.14 EOL extended security maintenance (e.g., `70649db1605f ima: Fix use-after-free on a dentry's dname.name`, `82e0fdaff600 aoe: fix the potential use-after-free problem in more places`, `bda8e4d0e17a UPSTREAM: bpf: Fix toctou on read-only map's constant scalar tracking`).
- **MediaTek / Mali GPU Security Patches**: Includes `ALPS08022800` (`CVE-2022-28350`), `ALPS07934674` (`CVE-2023-26083`), `ALPS07919940` (`CVE-2022-46781`), `ALPS07997876` (`CVE-2023-28147`), `ALPS07888948` (`CVE-2022-46395`), `ALPS07887650` (`CVE-2022-46396`), `ALPS07829789` (`CVE-2022-42716`), `ALPS07589161` (`CVE-2022-36449`), plus `bb764eaf2383` (`drivers: mediatek: vow: kernel Security Issue`).
- **Syscall & Memory Safety Fixes**:
  - `f1de22fba499`: `fix(fs): clamp max_fd to fdtable size in __range_close()`
  - `09060f43a72b`: `fix(fork): propagate copy_struct_from_user error in clone3`
  - `080400d0031e`, `f642f364e2b4`, `553b9fbf5d0d`, `d0bbd4afe43c`: upstream Binder race / async buffer / reader fixes.
  - `7cf2382afd05`, `08c6a032d0c1`, `ab62c5a08d80`, `d2cdde80c238`: upstream BPF verifier/sockmap/stackmap fixes.

---

## 2. FRX Security Hardening & Policy Preservation

1. **SELinux Enforcing Preserved**:
   - `CONFIG_SECURITY_SELINUX=y`
   - `CONFIG_SECURITY_SELINUX_DEVELOP=y`
   - `# CONFIG_SECURITY_SELINUX_DISABLE is not set`
   - `# CONFIG_SECURITY_SELINUX_BOOTPARAM is not set`
   - `CONFIG_SECURITY_SELINUX_CHECKREQPROT_VALUE=0`
   - Never sets SELinux permissive as a compatibility workaround.
2. **Unprivileged eBPF Hardening**:
   - Enabled `CONFIG_BPF_UNPRIV_DEFAULT_OFF=y` in `configs/common.config`, setting `/proc/sys/kernel/unprivileged_bpf_disabled=2` by default to reduce unprivileged BPF verifier attack surface while keeping privileged `bpfloader`/`netbpfload`/`netd` fully functional.
3. **Stack & Memory Protections**:
   - Preserved `CONFIG_CC_STACKPROTECTOR_STRONG=y`, `CONFIG_RANDOMIZE_BASE=y` (KASLR), `CONFIG_SECCOMP=y`, `CONFIG_SECCOMP_FILTER=y`, `CONFIG_SECURITY_PERF_EVENTS_RESTRICT=y`, `CONFIG_USERFAULTFD=y`, `# CONFIG_DEVMEM is not set`.
4. **Patch Discipline**:
   - `Makefile` `VERSION=4`, `PATCHLEVEL=14`, `SUBLEVEL=357`, `EXTRAVERSION=-openela` were **not** altered or spoofed.
   - No blind bulk cherry-picks were applied.
   - Clean non-root and optional BakaSU+SUSFS builds are strictly separated (`FRX-Universal-Chopin.zip` vs `FRX-Universal-Chopin-Root.zip`), with pinned BakaSU commit `ed3c98302882e9e47b03e71586962d9dd4d151ec`.

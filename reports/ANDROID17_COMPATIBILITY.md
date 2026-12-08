# FRX Universal Kernel — Android 15–17 Compatibility Engineering (`chopin`)

- **Target Kernel Base**: `4.14.357-openela-FRX-Universal` (non-GKI legacy MediaTek MT6893 kernel)
- **Primary Target**: Android 17 AOSP (and Android 15–16 AOSP / HyperOS ports)
- **Overall Status**: `TEST_CANDIDATE_READY` / `BUILD_SUCCESS_RUNTIME_NOT_RUN` (physical device testing required; kernel version is NOT spoofed in `Makefile`)

---

## 1. Subsystem Compatibility Matrix

### 1.1 Binder and IPC (`drivers/android/`, `include/uapi/linux/android/`)
- **Supported**:
  - `CONFIG_ANDROID_BINDER_IPC=y`, `CONFIG_ANDROID_BINDERFS=y`, `CONFIG_ANDROID_BINDER_DEVICES="binder,hwbinder,vndbinder"`.
  - `BINDER_SET_CONTEXT_MGR_EXT`, `BINDER_GET_NODE_DEBUG_INFO`, `BINDER_GET_NODE_INFO_FOR_REF`, `BINDER_ENABLE_ONEWAY_SPAM_DETECTION`, `BR_ONEWAY_SPAM_SUSPECT`, `dbitmap` descriptor lookup (`7655a874c90c`), 32-bit compat.
  - Preserves legacy HIDL (`hwbinder`) and vendor (`vndbinder`) interfaces needed by `chopin` proprietary vendor HALs.
- **Known Limitations on 4.14**:
  - `BINDER_FREEZE` / `BINDER_GET_FROZEN_INFO` / `BR_FROZEN_REPLY` are **not implemented** (`include/uapi/linux/android/binder.h:277,460`).
  - `BINDER_GET_EXTENDED_ERROR` and `BINDER_FEATURE_*` are absent.
  - **Userspace ROM requirement**: Cached-app Binder freezing (`ro.freeze.use_binder_freezer` / ActivityManager freezer) will fall back to cgroup freezer (`CONFIG_CGROUP_FREEZER=y` is enabled) or must not be forced as a hard requirement in userspace.

### 1.2 eBPF and Networking (`kernel/bpf/`, `arch/arm64/net/bpf_jit_comp.c`, `net/`)
- **Supported**:
  - Extensive upstream ~5.10-level eBPF backport already integrated in `kernel_mt6893` (`ringbuf.c`, `btf.c`, `sysfs_btf.c`, `bpf_inode_storage.c`, `bpf_local_storage.c`, `trampoline.c`, `bpf_iter.c`, `queue_stack_maps.c`).
  - ARM64 eBPF JIT with `BPF_JMP32`, `BPF_TAIL_CALL`, `BPF_XADD` (`CONFIG_BPF_JIT=y`, `CONFIG_BPF_JIT_ALWAYS_ON=y`).
  - `CONFIG_BPF_SYSCALL=y`, `CONFIG_CGROUP_BPF=y`, `CONFIG_NETFILTER_XT_MATCH_BPF=y`, `CONFIG_NET_CLS_BPF=y`, `CONFIG_NET_CLS_ACT=y`, `CONFIG_NET_SCH_INGRESS=y`, `CONFIG_NET_ACT_BPF=y` (enabled in FRX `common.config`), `CONFIG_BPF_UNPRIV_DEFAULT_OFF=y` (enabled in FRX `common.config`).
  - Tethering & routing: `CONFIG_XFRM_INTERFACE=y`, `CONFIG_INET_DIAG_DESTROY=y`, `CONFIG_WIREGUARD=y`, `CONFIG_IP_NF_TARGET_MASQUERADE=y`, `CONFIG_IP6_NF_NAT=y`, `CONFIG_IP6_NF_TARGET_MASQUERADE=y`, `CONFIG_IPV6_MULTIPLE_TABLES=y`, `CONFIG_NETFILTER_XT_MATCH_CGROUP=y`, `CONFIG_CGROUP_NET_PRIO=y`.
- **Transparent Documentation of Pre-existing `newuname` Hook & Gaps**:
  - Upstream commit `e930681220f7` in `kernel/sys.c` overrides `newuname().release` to `"5.10.246"` **only** when `current->comm` matches `bpfloader`, `netbpfload`, `netd`, or `uprobestats`. Global `uname` and `Makefile` remain genuine `4.14.357`.
  - `CONFIG_BPF_STREAM_PARSER` (`CONFIG_NET_SOCK_MSG`) is kept disabled (`# CONFIG_BPF_STREAM_PARSER is not set`) because `net/core/skmsg.c:493` in the upstream 4.14 tree has an incomplete backport (`undeclared identifier 'prot'`). Android `bpfloader` / `netd` / tethering do not require `BPF_STREAM_PARSER`.
  - `CONFIG_DEBUG_INFO_BTF` is not enabled (`vmlinux` BTF CO-RE for arbitrary kernel structs is unavailable). **Userspace ROM note**: Android 16–17 telemetry/uprobestats programs that strictly require `/sys/kernel/btf/vmlinux` BTF type info or >= 5.15/6.1 BPF helpers cannot load on 4.14 and require ROM-side compatibility shims or disabling strict telemetry eBPF programs if `bpfloader` rejects them.

### 1.3 SELinux and Security (`security/selinux/`, `kernel/seccomp.c`)
- **Supported**:
  - SELinux enforcing preserved (`CONFIG_SECURITY_SELINUX=y`, `# CONFIG_SECURITY_SELINUX_DISABLE is not set`, `# CONFIG_SECURITY_SELINUX_BOOTPARAM is not set`, `CHECKREQPROT_VALUE=0`).
  - `POLICYDB_VERSION_MAX = 31`, 6 policy capabilities (`network_peer_controls`, `open_perms`, `extended_socket_class`, `always_check_network`, `cgroup_seclabel`, `nnp_nosuid_transition`).
  - `CONFIG_SECCOMP_FILTER=y`, `CONFIG_CC_STACKPROTECTOR_STRONG=y`, `CONFIG_RANDOMIZE_BASE=y`, `CONFIG_USERFAULTFD=y`, `clone3()`, `P_PIDFD` waitid, `membarrier` sync-core, `close_range` clamp fix.
- **Userspace ROM note**: Android 16–17 `sepolicy` compilation (`checkpolicy` / `secilc`) must target policy version <= 31 (or rely on Android init/libselinux policy downgrade).

### 1.4 Memory, Cgroups, and Android Runtime
- **Supported**:
  - `CONFIG_PSI=y` (active by default, `# CONFIG_PSI_DEFAULT_DISABLED is not set`) for modern Android `lmkd` (no legacy in-kernel `lowmemorykiller`).
  - `memfd_create` wired on both ARM64 (`279`) and compat ARM32 (`385`), `CONFIG_SHMEM=y`, `CONFIG_TMPFS_XATTR=y`, `CONFIG_TMPFS_POSIX_ACL=y`, `CONFIG_FHANDLE=y`.
  - `CONFIG_CGROUPS=y`, `CONFIG_CGROUP_FREEZER=y`, `CONFIG_CGROUP_SCHED=y`, `CONFIG_CGROUP_CPUACCT=y`, `CONFIG_CGROUP_PIDS=y`, `CONFIG_CGROUP_NET_PRIO=y`, `CONFIG_MEMCG=y`, `CONFIG_MEMCG_SWAP=y`, `CONFIG_BLK_CGROUP=y`.
  - `CONFIG_ZRAM=y`, `CONFIG_ZRAM_WRITEBACK=y` (`CRYPTO_LZ4`, `CRYPTO_LZ4HC`, `CRYPTO_ZSTD`, `lzo`).
  - **Vendor ABI Preserved**: `CONFIG_ION=y`, `CONFIG_MTK_ION=y`, `CONFIG_ASHMEM=y`, `CONFIG_COMPAT=y`, `CONFIG_COMPAT_VDSO=y`, 4KB page size.
- **Known Limitations on 4.14**:
  - `CONFIG_DMABUF_HEAPS` (`drivers/dma-buf/heaps/`) is absent on 4.14; Android 15–17 userspace `libdmabufheap` / gralloc must keep `/dev/ion` fallback or use MTK ION vendor HAL.
  - Android 17 GKI / KMI expectations cannot be fully met by an out-of-tree non-GKI 4.14 kernel; physical boot & `bpfloader` verification on the target Android 17 ROM is mandatory before claiming runtime compatibility.

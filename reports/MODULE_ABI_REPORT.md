# FRX Universal Kernel — Module & Symbol ABI Report (`chopin`)

- **Reference ROM Status**: `REFERENCE_ROM_REQUIRED` (no vendor `.ko` modules, `modules.load`, `modules.dep`, or `boot.img` present under `reference/aosp/` or `reference/hyperos/`).
- **Kernel Release Strings**:
  - Baseline: `4.14.357-openela-gbad4c12c5092` (`CONFIG_LOCALVERSION=""`, `CONFIG_LOCALVERSION_AUTO=y`)
  - Universal / Universal-Root: `4.14.357-openela-FRX-Universal` (`CONFIG_LOCALVERSION="-FRX-Universal"`, `# CONFIG_LOCALVERSION_AUTO is not set`)

---

## 1. Built-In vs Loadable Kernel Modules

- `CONFIG_MODULES=y`, `CONFIG_MODVERSIONS=y`, `CONFIG_MODULE_SRCVERSION_ALL=y` are enabled.
- Across `baseline`, `universal`, and `universal-root` resolved `.config` files, **0 drivers are configured as `=m`** — all enabled `chopin` drivers (WLAN `gen4m`, Mali GPU, audio, touchscreen, camera, USB, UFS, filesystems) are compiled built-in (`=y`).
- If a target ROM loads external vendor `.ko` modules (none observed in workspace), module loading depends on `vermagic` (`4.14.357-openela-FRX-Universal SMP preempt mod_unload modversions aarch64`) and `CONFIG_MODVERSIONS` symbol CRCs. **Do NOT force-load mismatched modules.**

---

## 2. Exported Symbol CRC Comparison (`Module.symvers`)

| Comparison | Base Symbols | Target Symbols | Unchanged CRC | Changed CRC | Removed | Added |
|---|---|---|---|---|---|---|
| `baseline` -> `universal` | 11,938 | 11,953 | 7,976 | 3,962 | 0 | 15 |
| `universal` -> `universal-root` | 11,953 | 11,953 | 11,806 | 147 | 0 | 0 |

### Analysis of Symbol Changes
- **Zero removed symbols** in both `universal` and `universal-root`.
- **15 added symbols** in `universal` (from enabling `CGROUP_NET_PRIO`, `CGROUP_PIDS`, `IP6_NF_NAT`, `IP6_NF_TARGET_MASQUERADE`, `NET_CLS_CGROUP`):
  - `net_cls_cgrp_subsys_{enabled,on_dfl}_key`, `net_prio_cgrp_subsys_{enabled,on_dfl}_key`, `pids_cgrp_subsys_{enabled,on_dfl}_key`, `task_cls_state`, `nf_nat_masquerade_ipv6*`, `nf_nat_ipv6*`, `nf_nat_icmpv6_reply_translation`.
- **CRC changes (`3,962` in `baseline -> universal`, `147` in `universal -> universal-root`)**:
  - Expected side effect of `CONFIG_FHANDLE=y` / `CONFIG_CGROUP_PIDS=y` / `CONFIG_F2FS_FS_COMPRESSION=y` / `CONFIG_NET_ACT_BPF=y` modifying core struct layouts (`struct task_struct`, `struct cgroup`, `struct net`), and in `universal-root` from `CONFIG_KSU_SUSFS=y` VFS struct additions (`set_anon_super`, `vfs_create`, `d_path`, etc.).
  - Because `chopin` has 0 in-tree `=m` modules, built-in drivers link directly with zero mismatch. External out-of-tree `.ko` modules (if any exist in a ROM) would require rebuilding against `output/universal/Module.symvers` or verifying `REFERENCE_ROM_REQUIRED`.

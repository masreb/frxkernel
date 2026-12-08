# FRX Universal Kernel — Physical Runtime Test Plan (`chopin`)

- **Current Status**: `TEST_CANDIDATE_READY` / `BUILD_SUCCESS_RUNTIME_NOT_RUN` (`REFERENCE_ROM_REQUIRED`)
- **Diagnostic Script**: `/root/FRX_KERNEL/scripts/collect_runtime_diag.sh`

---

## 1. Pre-Flash Safety Checklist

1. **Confirm Device**: Only flash on `chopin` (POCO X3 GT / Redmi Note 10 Pro 5G). `anykernel.chopin.sh` enforces `do.devicecheck=1` and aborts on non-matching devices.
2. **Backup Stock `boot.img` First**:
   ```bash
   # In TWRP/OrangeFox or rooted adb shell (check active slot _a / _b):
   getprop ro.boot.slot_suffix
   dd if=/dev/block/by-name/boot$(getprop ro.boot.slot_suffix) of=/sdcard/stock_boot_backup.img bs=1048576
   ```
3. **Never touch `dtbo`, `vbmeta`, `super`, `userdata`, or preloader/firmware** during initial testing.
4. **Select Variant**:
   - First test clean non-root: `FRX-Universal-Chopin.zip`
   - Only after clean non-root passes, test root variant if desired: `FRX-Universal-Chopin-Root.zip`
   - Note: Because `reference/aosp/` and `reference/hyperos/` were unavailable at build time, verify whether the target ROM's `boot.img` uses separate DTB (boot header v2, handled automatically by AnyKernel3 preserving existing `$SPLITIMG/dtb`) or appended DTB (if needed, `Image.gz-dtb` is provided in `/root/FRX_KERNEL/output/`).

---

## 2. Boot & Diagnostic Collection Procedure

1. Flash `FRX-Universal-Chopin.zip` in custom recovery (or test temporarily with `fastboot boot` if a repacked boot image is prepared from `stock_boot_backup.img`).
2. After Android reaches launcher (or if bootlooping into recovery/adb):
   ```bash
   adb push /root/FRX_KERNEL/scripts/collect_runtime_diag.sh /data/local/tmp/
   adb shell chmod +x /data/local/tmp/collect_runtime_diag.sh
   adb shell sh /data/local/tmp/collect_runtime_diag.sh /data/local/tmp/frx_diag
   adb pull /data/local/tmp/frx_diag ./frx_diag_chopin
   ```

---

## 3. Pass/Fail Criteria (Both Profile A: AOSP 16–17 & Profile B: HyperOS 3/4)

| Area | Verification Check | Expected Pass Result |
|---|---|---|
| **Boot & Version** | `01_kernel_release.txt` | `4.14.357-openela-FRX-Universal` |
| **SELinux** | `10_selinux.txt` | `Enforcing` (`1`), policy loaded cleanly |
| **eBPF / Netd** | `06_bpf_status.txt` | `/sys/fs/bpf` populated, zero fatal `BpfLoader`/`NetBpfLoad`/`netd` errors |
| **Binder IPC** | `05_binder_status.txt` | `/dev/binderfs`, `binder`, `hwbinder`, `vndbinder` active; no framework crash |
| **EROFS / F2FS** | `07_mounts.txt`, `08_fs_errors.txt` | System/vendor/product & `/data` mounted RW/RO without EROFS/F2FS decompression errors |
| **Display & 120Hz** | `13_display.txt` | Panel `k10a` initializes, 60/90/120Hz switching works, `lm36273` brightness smooth |
| **Hardware** | `03_dmesg.txt`, `04_logcat.txt` | Wi-Fi, BT, GPS, RIL/modem, audio (`cs35l41`), fingerprint (`GF3658`), haptics (`aw8697`), USB OTG & fast charging (`ares_charger`/`bq2597x`), camera all functional |
| **Battery <10%** | `12_battery.txt`, `13_display.txt` | Drain below 10% (e.g. 9% -> 5%) while screen on and verify no unexpected black screen; capture `brightness`, `actual_brightness`, `voltage_now`, `capacity` |
| **Suspend / Pstore** | `14_suspend.txt`, `15_pstore/` | Deep sleep (`suspend_stats` successes > 0), no kernel panics/ramoops in `/sys/fs/pstore` |
| **Recovery (if failed)** | Restore `stock_boot_backup.img` | `dd` or `fastboot flash boot_<slot> stock_boot_backup.img` restores stock boot immediately |

Only after all checks pass on physical hardware may status be promoted to `VERIFIED_RUNTIME_COMPATIBLE`.

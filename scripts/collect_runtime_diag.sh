#!/system/bin/sh
# SPDX-License-Identifier: GPL-2.0
# Read-only runtime diagnostic collector for FRX Universal Kernel (chopin)
# Safe for adb shell execution; makes zero persistent device/partition changes.

set -u

TS=$(date '+%Y%m%d-%H%M%S' 2>/dev/null || echo "unknown")
OUT_BASE="${1:-/data/local/tmp/frx_diag_$TS}"
mkdir -p "$OUT_BASE" || {
    echo "ERROR: Cannot create output directory: $OUT_BASE" >&2
    exit 1
}

echo "FRX Universal Kernel Runtime Diagnostics (Read-Only)" | tee "$OUT_BASE/summary.txt"
echo "Timestamp: $TS" >> "$OUT_BASE/summary.txt"

run_cap() {
    local name="$1"
    shift
    {
        echo "### CMD: $*"
        "$@" 2>&1 || echo "[exit=$?]"
    } > "$OUT_BASE/${name}.txt"
}

# 1. Kernel release & version
run_cap "01_kernel_release" sh -c 'uname -a; cat /proc/version 2>/dev/null; getprop ro.product.device 2>/dev/null; getprop ro.build.version.release 2>/dev/null; getprop ro.build.version.sdk 2>/dev/null'

# 2. Kernel config (/proc/config.gz)
if [ -r /proc/config.gz ]; then
    gzip -dc /proc/config.gz > "$OUT_BASE/02_kernel_config.txt" 2>&1 || true
else
    echo "/proc/config.gz not readable (requires root or IKCONFIG_PROC)" > "$OUT_BASE/02_kernel_config.txt"
fi

# 3. dmesg
run_cap "03_dmesg" dmesg

# 4. logcat (recent dump, non-blocking)
run_cap "04_logcat" logcat -d -v threadtime

# 5. Binder status
run_cap "05_binder_status" sh -c '
    ls -la /dev/binder* /dev/hwbinder* /dev/vndbinder* /dev/binderfs 2>/dev/null || true
    for f in /sys/kernel/debug/binder/stats /sys/kernel/debug/binder/state /dev/binderfs/binder_logs/stats; do
        if [ -r "$f" ]; then
            echo "--- $f ---"
            head -n 100 "$f"
        fi
    done
'

# 6. BPF loading status
run_cap "06_bpf_status" sh -c '
    ls -la /sys/fs/bpf 2>/dev/null || true
    find /sys/fs/bpf -maxdepth 3 2>/dev/null || true
    logcat -d -s BpfLoader NetBpfLoad netd LibBpfLoader 2>/dev/null | tail -n 200 || true
    dmesg | grep -iE "bpf|ebpf" | tail -n 100 || true
'

# 7. Mounted filesystems
run_cap "07_mounts" cat /proc/mounts

# 8. EROFS & F2FS mount/runtime errors
run_cap "08_fs_errors" sh -c '
    dmesg | grep -iE "erofs|f2fs|ext4|fs-verity|fscrypt|dm-verity|dm-crypt" | tail -n 200 || true
'

# 9. Loaded kernel modules
run_cap "09_modules" cat /proc/modules

# 10. SELinux status
run_cap "10_selinux" sh -c '
    getenforce 2>/dev/null || true
    cat /sys/fs/selinux/enforce 2>/dev/null || true
    echo ""
    cat /sys/fs/selinux/policyvers 2>/dev/null || true
    echo ""
    ls -1 /sys/fs/selinux/policy_capabilities 2>/dev/null || true
'

# 11. Thermal status
run_cap "11_thermal" sh -c '
    for tz in /sys/class/thermal/thermal_zone*; do
        [ -d "$tz" ] || continue
        echo "$(basename "$tz"): type=$(cat "$tz/type" 2>/dev/null) temp=$(cat "$tz/temp" 2>/dev/null)"
    done
    for cd in /sys/class/thermal/cooling_device*; do
        [ -d "$cd" ] || continue
        echo "$(basename "$cd"): type=$(cat "$cd/type" 2>/dev/null) cur=$(cat "$cd/cur_state" 2>/dev/null)/$(cat "$cd/max_state" 2>/dev/null)"
    done
'

# 12. Battery & fuel gauge status (bq27z561 / power_supply)
run_cap "12_battery" sh -c '
    for ps in /sys/class/power_supply/*; do
        [ -d "$ps" ] || continue
        echo "=== $(basename "$ps") ==="
        for f in type status capacity capacity_level voltage_now current_now temp health charge_full charge_full_design shutdown_delay; do
            [ -r "$ps/$f" ] && echo "  $f=$(cat "$ps/$f" 2>/dev/null)"
        done
    done
'

# 13. Display & backlight status (lm36273 / k10a / DRM)
run_cap "13_display" sh -c '
    for bl in /sys/class/backlight/* /sys/class/leds/lcd-backlight; do
        [ -d "$bl" ] || continue
        echo "=== $bl ==="
        for f in brightness max_brightness actual_brightness bl_power; do
            [ -r "$bl/$f" ] && echo "  $f=$(cat "$bl/$f" 2>/dev/null)"
        done
    done
    for drm in /sys/class/drm/card*-*; do
        [ -d "$drm" ] || continue
        echo "=== $drm ==="
        for f in status enabled dpms modes; do
            [ -r "$drm/$f" ] && echo "  $f=$(head -n 5 "$drm/$f" 2>/dev/null)"
        done
    done
    dumpsys display 2>/dev/null | head -n 120 || true
'

# 14. Suspend statistics & wakeup sources
run_cap "14_suspend" sh -c '
    cat /sys/power/state 2>/dev/null || true
    cat /sys/power/mem_sleep 2>/dev/null || true
    cat /sys/power/suspend_stats/* 2>/dev/null || true
    head -n 50 /sys/kernel/debug/wakeup_sources 2>/dev/null || true
'

# 15. Pstore / ramoops
if [ -d /sys/fs/pstore ]; then
    mkdir -p "$OUT_BASE/15_pstore"
    ls -la /sys/fs/pstore > "$OUT_BASE/15_pstore/listing.txt" 2>&1 || true
    cp -f /sys/fs/pstore/* "$OUT_BASE/15_pstore/" 2>/dev/null || true
else
    echo "/sys/fs/pstore not present" > "$OUT_BASE/15_pstore.txt"
fi

echo "Diagnostics saved under: $OUT_BASE" | tee -a "$OUT_BASE/summary.txt"

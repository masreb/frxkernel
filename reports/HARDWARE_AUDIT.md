# FRX Universal Kernel — Hardware Compatibility & Low-Battery Investigation (`chopin`)

- **Device**: POCO X3 GT / Redmi Note 10 Pro 5G (`chopin`)
- **SoC / Platform**: MediaTek Dimensity 1100 (`MT6893` / `k6891v1_64`, `CONFIG_MACH_MT6893=y`, `CONFIG_MTK_PLATFORM="mt6885"`)
- **Kernel Release**: `4.14.357-openela-FRX-Universal`

---

## 1. Hardware Subsystem Audit

All core `chopin` hardware drivers from `arch/arm64/configs/chopin_defconfig` are preserved built-in (`=y`) in both `common.config` and `hyperos.config`:

| Subsystem | Enabled Configs / Drivers in `chopin_defconfig` | Status |
|---|---|---|
| **CPU & EAS / DVFS** | `CONFIG_MTK_CPU_FREQ=y`, `CONFIG_DEFAULT_USE_ENERGY_AWARE=y`, `CONFIG_MTK_SCHED_EAS_POWER_SUPPORT=y`, `CONFIG_MTK_SCHED_MULTI_GEARS=y`, `CONFIG_UCLAMP_TASK=y`, `CONFIG_SCHED_TUNE=y`, `CONFIG_MTK_PTPOD=y`, `CONFIG_MTK_FPSGO_V3=y` | Preserved |
| **GPU & Userspace ABI** | `CONFIG_MTK_GPU_SUPPORT=y`, `CONFIG_MTK_GPU_VERSION="mali valhall r32p1"`, `CONFIG_EXTRA_FIRMWARE="valhall-1691526.wa"`, `CONFIG_MTK_GPU_COMMON_DVFS_SUPPORT=y`, `CONFIG_MTK_PTPOD_GPU=y` | Preserved (no ABI-breaking Mali upgrade) |
| **Display & 120Hz Panel** | `CONFIG_DRM=y`, `CONFIG_DRM_MEDIATEK=y`, `CONFIG_DRM_PANEL_K10A_36_02_0A_DSC_VDO=y`, `CONFIG_DRM_PANEL_K10A_42_02_0B_DSC_VDO=y`, `CONFIG_LEDS_MTK_DISP=y`, `CONFIG_PWM_MTK_DISP=y`, `CONFIG_MI_ESD_CHECK=y` (`60Hz` / `90Hz` / `120Hz` modes in both `panel-k10a-*`) | Preserved |
| **Backlight / Bias IC** | `drivers/gpu/drm/panel/leds-lm36273.c` (`lm36273_bl_bias_conf`, `lm36273_bias_enable`, `lm36273_brightness_set`) | Preserved |
| **Touchscreen & DT2W** | `CONFIG_TOUCHSCREEN_FOCALTECH=y`, `CONFIG_TOUCHSCREEN_NT36xxx_HOSTDL_SPI=y`, `CONFIG_TOUCHSCREEN_XIAOMI_TOUCHFEATURE=y`, `drivers/input/touchscreen/double_click.c` (`is_tp_doubleclick_enable()`) | Preserved |
| **Fingerprint** | `CONFIG_MTK_FINGERPRINT_SUPPORT=y`, `CONFIG_MTK_FINGERPRINT_SELECT="GF3658"` | Preserved |
| **Audio & Haptics** | `CONFIG_SND_SOC_MT6885_MT6359=y`, `CONFIG_SND_SOC_CS35L41_I2C=y`, `CONFIG_SND_SOC_CS35L41_CHOPIN=y`, `CONFIG_INPUT_AW8697_HAPTIC=y` | Preserved |
| **Wi-Fi / BT / GPS / NFC** | `CONFIG_MTK_COMBO_CHIP_CONSYS_6893=y`, `CONFIG_MTK_COMBO_WIFI=y`, `CONFIG_MTK_COMBO_BT=y`, `CONFIG_MTK_COMBO_GPS=y`, `CONFIG_NFC=y`, `CONFIG_NFC_CHIP_SUPPORT=y` | Preserved |
| **Modem / RIL** | `CONFIG_MTK_MD1_SUPPORT=25`, `CONFIG_MTK_ECCCI_C2K=y`, `CONFIG_MTK_MDDP_SUPPORT=y` | Preserved |
| **USB / Charging / PMIC** | `CONFIG_USB_MTU3=y`, `CONFIG_USB_XHCI_MTK_SUSPEND=y`, `CONFIG_ARES_CHARGER=y`, `CONFIG_MT6360_PMU_CHARGER=y`, `CONFIG_BQ2597X_CHARGE_PUMP=y`, `CONFIG_FUEL_GAUGE_BQ27Z561=y`, `CONFIG_MTK_PMIC_CHIP_MT6359P=y`, `CONFIG_TCPC_MT6360=y` | Preserved |
| **Thermal / Sensors / Suspend** | `CONFIG_THERMAL=y`, `CONFIG_MTK_EARA_THERMAL=y`, `CONFIG_MTK_SENSOR_ARCHITECTURE="2.0"`, `CONFIG_WQ_POWER_EFFICIENT_DEFAULT=y`, `CONFIG_PM_DEBUG=y`, `CONFIG_XM_LPM_STATE_RECORDS=y` | Preserved |

---

## 2. Battery Low-Level (<10%) Black Screen Investigation

Investigated `drivers/power/supply/mediatek/battery_ares/bq27z561_fg.c`, `drivers/misc/mediatek/pmic/mt6359p/v1/pmic_throttling_dlpt.c`, `drivers/misc/mediatek/include/mt-plat/mt6893/include/mach/mtk_pmic.h`, `drivers/misc/mediatek/thermal/mtk_cooler_backlight_cus.c`, `drivers/misc/mediatek/leds/leds-mtk-disp.c`, `drivers/gpu/drm/panel/leds-lm36273.c`, and `drivers/gpu/drm/panel/panel-k10a-*.c`:

1. **External Fuel Gauge (`bq27z561_fg.c`)**:
   - `chopin_defconfig` sets `CONFIG_MTK_DISABLE_GAUGE=y` and `CONFIG_FUEL_GAUGE_BQ27Z561=y`.
   - `bq27z561_fg.c:1337-1430` implements `shutdown_delay` with `SHUTDOWN_VOL = 3400` mV and `SHUTDOWN_DELAY_VOL = 3300` mV, evaluated **only when `val->intval == 0` (0% SOC)** to hold reported SOC at 1% until VBAT drops to `<= 3300` mV. No 10% threshold or display blanking exists.
2. **PMIC Throttling / Low Battery Protection (`mtk_pmic.h`, `pmic_throttling_dlpt.c`)**:
   - Because `CONFIG_MTK_DISABLE_GAUGE=y`, `mtk_pmic.h:40-42` defines `DISABLE_DLPT_FEATURE`.
   - `pmic_throttling_dlpt.c:541` sets `BAT_PERCENT_LINIT = 15`, and `dlpt_psy_event()` checks `uisoc <= 15`. However, **no display, DRM, panel, or backlight driver registers via `register_battery_percent_notify` or `register_low_battery_notify`**.
   - Voltage-based protection (`POWER_INT0_VOLT = 3400` mV, `POWER_INT1_VOLT = 3250` mV, `POWER_INT2_VOLT = 3100` mV, `POWER_UVLO_VOLT_LEVEL = 2600` mV) throttles CPU/GPU/modem/flashlight to prevent brownout; these safety protections were left untouched per `/root/pk.txt` §7.
3. **Display / Backlight (`leds-lm36273.c`, `panel-k10a-*.c`, `mtk_cooler_backlight_cus.c`)**:
   - `leds-lm36273.c` controls `LP36273_DISP_BB_LSB/MSB` and `LP36273_DISP_BL_ENABLE` via `bl_level_remap[2048]` (`level=0` disables BL; `level=1` maps to `2/2047`).
   - `mtk_cooler_backlight_cus.c` only responds to thermal zone cooling state (`setMaxBrightness`), not battery capacity.
4. **Conclusion**: **No provable kernel-source bug causing a <10% battery black screen was found.** Therefore, no speculative code patch was applied. Physical runtime observation using `scripts/collect_runtime_diag.sh` (section `12_battery.txt` and `13_display.txt`) should be used if a specific ROM exhibits low-battery dimming or blanking.

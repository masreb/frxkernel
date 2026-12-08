#!/bin/bash
# SPDX-License-Identifier: GPL-2.0
# Reusable FRX Universal Kernel build script for chopin (MT6893)

set -euo pipefail

WORKSPACE="/root/FRX_KERNEL"
SOURCE_DIR="$WORKSPACE/source"
CONFIGS_DIR="$WORKSPACE/configs"
TOOLCHAIN_DIR="$WORKSPACE/toolchains/proton-clang"
AK3_TEMPLATE_DIR="$WORKSPACE/toolchains/AnyKernel3"
AK3_SCRIPT_TEMPLATE="$WORKSPACE/scripts/anykernel.chopin.sh"
BUILD_ROOT="$WORKSPACE/build"
OUTPUT_ROOT="$WORKSPACE/output"
LOGS_DIR="$WORKSPACE/logs"

export CCACHE_DIR="$WORKSPACE/.ccache"

PROFILE="universal"
WITH_ROOT=false
BUILD_JOBS=4
DO_CLEAN=false
DO_ZIP=true
PINNED_BAKASU_REF="${BAKASU_REF:-ed3c98302882e9e47b03e71586962d9dd4d151ec}"

usage() {
    cat <<'EOF'
Usage: build_kernel.sh [OPTIONS]
  --profile {baseline|aosp|hyperos|universal}  Target build profile (default: universal)
  --root                                       Enable optional BakaSU + SUSFS v2.4.0
  --jobs N                                     Parallel make jobs (default: 4)
  --clean                                      Clean only this variant's build directory before building
  --no-zip                                     Skip AnyKernel3 ZIP creation
  -h, --help                                   Show this help
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        --profile)
            PROFILE="${2:-}"
            shift 2
            ;;
        --root)
            WITH_ROOT=true
            shift
            ;;
        --jobs)
            BUILD_JOBS="${2:-}"
            shift 2
            ;;
        --clean)
            DO_CLEAN=true
            shift
            ;;
        --no-zip)
            DO_ZIP=false
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            echo "Unknown option: $1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

case "$PROFILE" in
    baseline|aosp|hyperos|universal) ;;
    *)
        echo "Unsupported profile: $PROFILE" >&2
        exit 2
        ;;
esac

if ! [[ "$BUILD_JOBS" =~ ^[0-9]+$ ]] || [[ "$BUILD_JOBS" -lt 1 ]]; then
    echo "Invalid --jobs value: $BUILD_JOBS" >&2
    exit 2
fi

if [[ "$PROFILE" == "baseline" && "$WITH_ROOT" == true ]]; then
    echo "Error: --profile baseline must remain clean non-root" >&2
    exit 2
fi

if [[ ! -x "$TOOLCHAIN_DIR/bin/clang" ]]; then
    echo "Missing Proton Clang 15 at $TOOLCHAIN_DIR" >&2
    exit 1
fi

case "$PROFILE" in
    baseline)
        VARIANT="baseline"
        FRAGMENTS=()
        ZIP_NAME=""
        KERNEL_STRING="FRX-Baseline-Chopin (Stock Test Reference)"
        ;;
    aosp)
        VARIANT="aosp"
        FRAGMENTS=("$CONFIGS_DIR/common.config" "$CONFIGS_DIR/aosp.config")
        ZIP_NAME="FRX-AOSP-Chopin.zip"
        KERNEL_STRING="FRX-Universal-Chopin AOSP (EXPERIMENTAL TEST CANDIDATE - REFERENCE_ROM_REQUIRED)"
        ;;
    hyperos)
        VARIANT="hyperos"
        FRAGMENTS=("$CONFIGS_DIR/common.config" "$CONFIGS_DIR/hyperos.config")
        ZIP_NAME="FRX-HyperOS-Chopin.zip"
        KERNEL_STRING="FRX-Universal-Chopin HyperOS (EXPERIMENTAL TEST CANDIDATE - REFERENCE_ROM_REQUIRED)"
        ;;
    universal)
        VARIANT="universal"
        FRAGMENTS=("$CONFIGS_DIR/common.config" "$CONFIGS_DIR/aosp.config" "$CONFIGS_DIR/hyperos.config")
        ZIP_NAME="FRX-Universal-Chopin.zip"
        KERNEL_STRING="FRX-Universal-Chopin (EXPERIMENTAL TEST CANDIDATE - REFERENCE_ROM_REQUIRED)"
        ;;
esac

if [[ "$WITH_ROOT" == true ]]; then
    VARIANT="${VARIANT}-root"
    ZIP_NAME="${ZIP_NAME%.zip}-Root.zip"
    KERNEL_STRING="FRX-Universal-Chopin-Root BakaSU+SUSFS (EXPERIMENTAL TEST CANDIDATE - REFERENCE_ROM_REQUIRED)"
fi

BUILD_DIR="$BUILD_ROOT/$VARIANT"
VARIANT_OUT="$OUTPUT_ROOT/$VARIANT"
LOG_FILE="$LOGS_DIR/${VARIANT}_build.log"

mkdir -p "$BUILD_ROOT" "$OUTPUT_ROOT" "$VARIANT_OUT" "$LOGS_DIR"

exec 9> "$WORKSPACE/.build.lock"
flock 9

if [[ "$DO_CLEAN" == true ]]; then
    echo "Cleaning build directory for variant '$VARIANT': $BUILD_DIR"
    rm -rf "$BUILD_DIR"
fi
mkdir -p "$BUILD_DIR"

export PATH="$TOOLCHAIN_DIR/bin:$PATH"
CLANG_VER=$("$TOOLCHAIN_DIR/bin/clang" --version | head -n 1)
TC_COMMIT=$(git -C "$TOOLCHAIN_DIR" rev-parse HEAD)
KERNEL_COMMIT=$(git -C "$SOURCE_DIR" rev-parse HEAD)

KMAKE=(
    make -C "$SOURCE_DIR" O="$BUILD_DIR" ARCH=arm64
    CC="ccache clang" LLVM=1 LLVM_IAS=1
    CROSS_COMPILE=aarch64-linux-gnu-
    CROSS_COMPILE_ARM32=arm-linux-gnueabi-
)

unset KBUILD_KSU
BAKASU_COMMIT="none"

{
    echo "=== FRX Kernel Build: variant=$VARIANT profile=$PROFILE root=$WITH_ROOT jobs=$BUILD_JOBS ==="
    echo "Start: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "Source commit: $KERNEL_COMMIT"
    echo "Toolchain: $CLANG_VER ($TC_COMMIT)"

    if [[ "$WITH_ROOT" == true ]]; then
        export BAKASU_REF="$PINNED_BAKASU_REF"
        sh "$SOURCE_DIR/scripts/prepare-bakasu.sh"
        export KBUILD_KSU=1
        echo "BakaSU commit: $(git -C "$SOURCE_DIR/.bakasu/KernelSU" rev-parse HEAD)"
    fi

    START_TS=$(date +%s)

    "${KMAKE[@]}" chopin_defconfig

    if [[ ${#FRAGMENTS[@]} -gt 0 ]]; then
        (cd "$SOURCE_DIR" && scripts/kconfig/merge_config.sh -m -O "$BUILD_DIR" "$BUILD_DIR/.config" "${FRAGMENTS[@]}")
        "${KMAKE[@]}" olddefconfig
    fi

    if [[ "$WITH_ROOT" == true ]]; then
        (cd "$SOURCE_DIR" && bash scripts/configure-bakasu.sh "$BUILD_DIR/.config" susfs "${KMAKE[@]}")
        if ! grep -Fxq "CONFIG_KSU=y" "$BUILD_DIR/.config" || ! grep -Fxq "CONFIG_KSU_SUSFS=y" "$BUILD_DIR/.config"; then
            echo "ERROR: Root mode failed to enable CONFIG_KSU=y and CONFIG_KSU_SUSFS=y" >&2
            exit 1
        fi
    else
        if grep -Eq '^CONFIG_KSU(_[A-Z0-9_]+)?=[ym]$' "$BUILD_DIR/.config"; then
            echo "ERROR: Non-root build unexpectedly enables CONFIG_KSU" >&2
            exit 1
        fi
    fi

    "${KMAKE[@]}" -j"$BUILD_JOBS" security/selinux/ init/
    "${KMAKE[@]}" -j"$BUILD_JOBS" Image.gz-dtb

    END_TS=$(date +%s)
    DURATION=$((END_TS - START_TS))
    echo "Build duration: ${DURATION}s"
} 2>&1 | tee "$LOG_FILE"

for req in "$BUILD_DIR/arch/arm64/boot/Image" \
           "$BUILD_DIR/arch/arm64/boot/Image.gz" \
           "$BUILD_DIR/arch/arm64/boot/Image.gz-dtb" \
           "$BUILD_DIR/arch/arm64/boot/dts/mediatek/mt6893.dtb" \
           "$BUILD_DIR/vmlinux" \
           "$BUILD_DIR/System.map" \
           "$BUILD_DIR/.config" \
           "$BUILD_DIR/include/config/kernel.release"; do
    if [[ ! -s "$req" ]]; then
        echo "ERROR: Expected build artifact missing or empty: $req" >&2
        exit 1
    fi
done

cp -f "$BUILD_DIR/arch/arm64/boot/Image" "$VARIANT_OUT/Image"
cp -f "$BUILD_DIR/arch/arm64/boot/Image.gz" "$VARIANT_OUT/Image.gz"
cp -f "$BUILD_DIR/arch/arm64/boot/Image.gz-dtb" "$VARIANT_OUT/Image.gz-dtb"
cp -f "$BUILD_DIR/arch/arm64/boot/dts/mediatek/mt6893.dtb" "$VARIANT_OUT/mt6893.dtb"
cp -f "$BUILD_DIR/vmlinux" "$VARIANT_OUT/vmlinux"
cp -f "$BUILD_DIR/System.map" "$VARIANT_OUT/System.map"
cp -f "$BUILD_DIR/.config" "$VARIANT_OUT/${VARIANT}.config"
cp -f "$BUILD_DIR/include/config/kernel.release" "$VARIANT_OUT/kernel.release"
if [[ -f "$BUILD_DIR/Module.symvers" ]]; then
    cp -f "$BUILD_DIR/Module.symvers" "$VARIANT_OUT/Module.symvers"
fi

KERNEL_RELEASE=$(cat "$VARIANT_OUT/kernel.release")
DURATION_LINE=$(grep -E '^Build duration:' "$LOG_FILE" | tail -n 1 | awk '{print $3}')
if [[ "$WITH_ROOT" == true && -d "$SOURCE_DIR/.bakasu/KernelSU" ]]; then
    BAKASU_COMMIT=$(git -C "$SOURCE_DIR/.bakasu/KernelSU" rev-parse HEAD)
fi

cat > "$VARIANT_OUT/build-info.txt" <<EOF
variant=$VARIANT
profile=$PROFILE
device=chopin
kernel_commit=$KERNEL_COMMIT
kernel_release=$KERNEL_RELEASE
toolchain=proton-clang-15
toolchain_commit=$TC_COMMIT
clang_version=$CLANG_VER
jobs=$BUILD_JOBS
duration=$DURATION_LINE
ksu_enabled=$WITH_ROOT
bakasu_commit=$BAKASU_COMMIT
EOF

(cd "$VARIANT_OUT" && sha256sum Image Image.gz Image.gz-dtb mt6893.dtb vmlinux System.map "${VARIANT}.config" kernel.release build-info.txt $(test -f Module.symvers && echo Module.symvers) > SHA256SUMS)

# Promote clean universal top-level images
if [[ "$VARIANT" == "universal" ]]; then
    cp -f "$VARIANT_OUT/Image.gz" "$OUTPUT_ROOT/Image.gz"
    cp -f "$VARIANT_OUT/Image.gz-dtb" "$OUTPUT_ROOT/Image.gz-dtb"
fi

if [[ "$DO_ZIP" == true && -n "$ZIP_NAME" ]]; then
    if [[ ! -d "$AK3_TEMPLATE_DIR" || ! -f "$AK3_SCRIPT_TEMPLATE" ]]; then
        echo "ERROR: AnyKernel3 template missing" >&2
        exit 1
    fi
    STAGE_AK3=$(mktemp -d "/tmp/frx_ak3_${VARIANT}.XXXXXX")
    trap 'rm -rf "$STAGE_AK3"' EXIT
    rsync -a --exclude='.git' --exclude='README.md' --exclude='*placeholder' "$AK3_TEMPLATE_DIR/" "$STAGE_AK3/"
    rm -rf "$STAGE_AK3/modules" "$STAGE_AK3/patch" "$STAGE_AK3/ramdisk"
    sed "s|__KERNEL_STRING__|$KERNEL_STRING|g" "$AK3_SCRIPT_TEMPLATE" > "$STAGE_AK3/anykernel.sh"
    chmod 0755 "$STAGE_AK3/anykernel.sh"
    # Ship Image.gz so AnyKernel3 preserves each target ROM's existing DTB layout cleanly
    cp -f "$VARIANT_OUT/Image.gz" "$STAGE_AK3/Image.gz"
    rm -f "$OUTPUT_ROOT/$ZIP_NAME"
    (cd "$STAGE_AK3" && zip -r9 "$OUTPUT_ROOT/$ZIP_NAME" ./* >/dev/null)
    unzip -t "$OUTPUT_ROOT/$ZIP_NAME" >/dev/null
    echo "Packaged and verified ZIP: $OUTPUT_ROOT/$ZIP_NAME"
fi

echo "=== Variant '$VARIANT' completed successfully (kernel_release=$KERNEL_RELEASE, duration=$DURATION_LINE) ==="

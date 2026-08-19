#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build TF-A BL31.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

ensure_patches() {
	if ! grep -q 'add_define,TRUSTY_SPD_WITH_GENERIC_SERVICES' \
		"$PROJECT_ROOT/tf-a/$TFA_BASE/services/spd/trusty/trusty.mk" 2>/dev/null ||
		! grep -q 'add_define,TEGRA_SKIP_CONSOLE' \
			"$PROJECT_ROOT/tf-a/$TFA_BASE/plat/nvidia/tegra/soc/t210/platform_t210.mk" \
			2>/dev/null; then
		TFA_BASE="$TFA_BASE" "$PROJECT_ROOT/build/apply-patches.sh" tf-a
	fi
}

ensure_patches
cd "$PROJECT_ROOT/tf-a/$TFA_BASE"

# v2.14 also supports native builds through the standard tool parameters.
if [[ $TFA_BASE == upstream ]]; then
	TOOLCHAIN_ARGS=(
		CC="${CROSS_COMPILE}gcc"
		CPP="${CROSS_COMPILE}gcc"
		AS="${CROSS_COMPILE}gcc"
		LD="${CROSS_COMPILE}gcc"
		OC="${CROSS_COMPILE}objcopy"
		OD="${CROSS_COMPILE}objdump"
		AR="${CROSS_COMPILE}gcc-ar"
		DTC=dtc
	)
else
	TOOLCHAIN_ARGS=(CROSS_COMPILE="$CROSS_COMPILE")
fi

make PLAT=tegra TARGET_SOC=t210 "${TOOLCHAIN_ARGS[@]}" distclean >/dev/null

# git am stamps fresh commit hashes on every run, and TF-A embeds git describe
# output, so name the recorded pin to keep the binary reproducible.
BUILD_STRING=$(git -C "$PROJECT_ROOT" ls-files -s "tf-a/$TFA_BASE" | awk '{print substr($2, 1, 8)}')

make PLAT=tegra TARGET_SOC=t210 "${TOOLCHAIN_ARGS[@]}" \
	RESET_TO_BL31=1 BUILD_STRING="$BUILD_STRING" \
	TZDRAM_BASE="$TZDRAM_BASE" TZDRAM_SIZE="$TZDRAM_SIZE" \
	SPD=trusty TRUSTY_SPD_WITH_GENERIC_SERVICES=1 \
	TEGRA_BL32_APPENDED=1 TEGRA_SKIP_CONSOLE=1 \
	bl31 -j"$(nproc)"

mkdir -p "$OUTPUT_DIR"
cp build/tegra/t210/release/bl31.bin "$OUTPUT_DIR/bl31.bin"
echo "$OUTPUT_DIR/bl31.bin  $(stat -c %s "$OUTPUT_DIR/bl31.bin") bytes"

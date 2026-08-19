#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build the hekate payload.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

ensure_patches() {
	if ! grep -q '^#define TZDRAM_SIZE_CFG SZ_8M' \
		"$PROJECT_ROOT/hekate/upstream/bootloader/l4t/l4t_config.inl" 2>/dev/null ||
		! grep -q '^#define HEKATE_INI_DIR[[:space:]]*"bootloader/ini-tz"' \
			"$PROJECT_ROOT/hekate/upstream/bootloader/config.h" 2>/dev/null; then
		"$PROJECT_ROOT/build/apply-patches.sh" hekate
	fi
}

[ -x "$DEVKITARM/bin/arm-none-eabi-gcc" ] || die "devkitARM not found at $DEVKITARM"

ensure_patches
cd "$PROJECT_ROOT/hekate/upstream"

export DEVKITARM
export PATH="$DEVKITARM/bin:$PATH"
make -j"$(nproc)"

mkdir -p "$OUTPUT_DIR"
cp output/hekate.bin "$OUTPUT_DIR/hekate.bin"
echo "$OUTPUT_DIR/hekate.bin  $(stat -c %s "$OUTPUT_DIR/hekate.bin") bytes"

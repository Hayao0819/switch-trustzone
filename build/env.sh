# SPDX-License-Identifier: MIT
#
# Shared build settings.
# shellcheck shell=bash

set -eEuo pipefail

PROJECT_ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)
OUTPUT_DIR=${OUTPUT_DIR:-$PROJECT_ROOT/build/out}
[[ $OUTPUT_DIR == /* ]] || OUTPUT_DIR=$PWD/$OUTPUT_DIR

# Which TF-A tree to build: fork is the base verified to boot.
TFA_BASE=${TFA_BASE:-fork}

# Empty means build natively.
CROSS_COMPILE=${CROSS_COMPILE-aarch64-unknown-linux-gnu-}

# hekate's makefile requires devkitARM specifically.
DEVKITARM=${DEVKITARM:-/opt/devkitpro/devkitARM}
[[ $DEVKITARM == /* ]] || DEVKITARM=$PWD/$DEVKITARM

if [[ $CROSS_COMPILE == */* && $CROSS_COMPILE != /* ]]; then
	CROSS_COMPILE=$PWD/$CROSS_COMPILE
fi

# TZDRAM_SIZE must equal hekate's TZDRAM_SIZE_CFG. BL31_SIZE is fixed by tegra_def.h.
TZDRAM_BASE=${TZDRAM_BASE:-0xFF800000}
TZDRAM_SIZE=${TZDRAM_SIZE:-0x00800000}
BL31_SIZE=${BL31_SIZE:-0x40000}

die() {
	echo "error: $*" >&2
	exit 1
}

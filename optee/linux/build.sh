#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build the switchroot L4T kernel with the OP-TEE driver.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../../build/env.sh"

readonly LINUX_DIR=$PROJECT_ROOT/optee/linux
readonly KERNEL_OUT=$LINUX_DIR/out
# switchroot's build flags; the -Wno-error list covers warnings gcc 7 did not have.
readonly KERNEL_CFLAGS="-march=armv8-a+simd+crypto+crc -mtune=cortex-a57 \
--param=l1-cache-line-size=64 --param=l1-cache-size=32 --param=l2-cache-size=2048 \
-Wno-error=maybe-uninitialized -Wno-error=address-of-packed-member \
-Wno-error=stringop-overread -Wno-error=stringop-truncation \
-Wno-error=array-bounds -Wno-error=address"

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-c PREFIX] [-o DIR]
		Build uImage and linux-modules.tar.gz from optee/linux/kernel-4.9 with
		CONFIG_TEE and CONFIG_OPTEE enabled.

		  -c PREFIX  cross compiler prefix (default: $CROSS_COMPILE)
		  -o DIR     output directory (default: $OUTPUT_DIR)
		  -h         show this help
	EOF
}

kmake() {
	make -C "$LINUX_DIR/kernel-4.9" O="$KERNEL_OUT" ARCH=arm64 \
		CROSS_COMPILE="$CROSS_COMPILE" KCFLAGS="$KERNEL_CFLAGS -fmacro-prefix-map=$LINUX_DIR/=" LOCALVERSION= \
		KBUILD_BUILD_USER=switch-tz KBUILD_BUILD_HOST=build \
		-j"$(nproc)" "$@"
}

main() {
	local _opt _release
	while getopts ':c:o:h' _opt; do
		case $_opt in
		c) CROSS_COMPILE=$(absolute_prefix "$OPTARG") ;;
		o) OUTPUT_DIR=$(absolute_path "$OPTARG") ;;
		h)
			usage
			exit 0
			;;
		:) usage_error "option -$OPTARG needs an argument" ;;
		*) usage_error "unknown option -$OPTARG" ;;
		esac
	done
	shift $((OPTIND - 1))
	(($# == 0)) || usage_error "unexpected argument: $1"
	[[ -e $LINUX_DIR/nvidia/.git && -e $LINUX_DIR/nvgpu/.git ]] ||
		die "optee/linux/nvidia and optee/linux/nvgpu are not checked out (git submodule update --init)"

	ensure_patches linux
	kmake tegra_linux_defconfig
	kmake Image.gz modules
	_release=$(<"$KERNEL_OUT/include/config/kernel.release")

	rm -rf "$KERNEL_OUT/modules"
	kmake INSTALL_MOD_PATH="$KERNEL_OUT/modules" INSTALL_MOD_STRIP=1 DEPMOD="$(command -v depmod)" modules_install
	rm -f "$KERNEL_OUT/modules/lib/modules/$_release"/{build,source}

	mkdir -p "$OUTPUT_DIR"
	mkimage -A arm64 -O linux -T kernel -C gzip -a 0x80200000 -e 0x80200000 \
		-n "switch-tz-$_release" -d "$KERNEL_OUT/arch/arm64/boot/Image.gz" "$OUTPUT_DIR/uImage" >/dev/null
	tar -czf "$OUTPUT_DIR/linux-modules.tar.gz" -C "$KERNEL_OUT/modules/lib" modules
	echo "$OUTPUT_DIR/uImage"
	echo "$OUTPUT_DIR/linux-modules.tar.gz  $_release"
}

main "$@"

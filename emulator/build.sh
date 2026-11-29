#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build the Tegra X1 QEMU.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-o DIR]
		Build qemu-system-aarch64 with the tegrax1 machine.

		  -o DIR  output directory (default: $OUTPUT_DIR)
		  -h      show this help
	EOF
}

parse_args() {
	local _opt
	while getopts ':o:h' _opt; do
		case $_opt in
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
}

main() {
	local _build_dir

	parse_args "$@"
	ensure_patches emulator
	# A build tree configured for another QEMU version does not reconfigure cleanly.
	_build_dir=$PROJECT_ROOT/emulator/build/$(submodule_pin emulator/upstream | cut -c1-12)

	mkdir -p "$_build_dir"
	cd "$_build_dir"
	[[ -f build.ninja ]] ||
		"$PROJECT_ROOT/emulator/upstream/configure" --target-list=aarch64-softmmu \
			--disable-docs --disable-werror --enable-gcrypt
	make -j"$(nproc)" qemu-system-aarch64

	mkdir -p "$OUTPUT_DIR"
	cp qemu-system-aarch64 "$OUTPUT_DIR/qemu-system-aarch64"
	echo "$OUTPUT_DIR/qemu-system-aarch64"
}

main "$@"

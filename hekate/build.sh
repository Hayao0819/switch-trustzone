#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build the hekate payload.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-c PREFIX] [-o DIR]
		Build the second-stage hekate payload and its Nyx, nyx-tz.bin.

		  -c PREFIX  arm-none-eabi cross compiler prefix (default: $HEKATE_CROSS_COMPILE)
		  -o DIR     output directory (default: $OUTPUT_DIR)
		  -h         show this help
	EOF
}

parse_args() {
	local _opt
	while getopts ':c:o:h' _opt; do
		case $_opt in
		c) HEKATE_CROSS_COMPILE=$(absolute_prefix "$OPTARG") ;;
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
	parse_args "$@"
	command -v "${HEKATE_CROSS_COMPILE}gcc" >/dev/null || die "${HEKATE_CROSS_COMPILE}gcc not found"

	ensure_patches hekate
	cd "$PROJECT_ROOT/hekate/upstream"

	# The makefiles only track flags, so objects from another toolchain would be reused.
	make PREFIX="$HEKATE_CROSS_COMPILE" clean >/dev/null
	make PREFIX="$HEKATE_CROSS_COMPILE" -j"$(nproc)"

	mkdir -p "$OUTPUT_DIR"
	cp output/hekate.bin "$OUTPUT_DIR/hekate.bin"
	cp output/nyx.bin "$OUTPUT_DIR/nyx-tz.bin"
	echo "$OUTPUT_DIR/hekate.bin  $(stat -c %s "$OUTPUT_DIR/hekate.bin") bytes"
}

main "$@"

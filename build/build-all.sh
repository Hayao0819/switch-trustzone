#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build all firmware images.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/env.sh"

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-t OS] [-b BASE] [-c PREFIX] [-a PREFIX] [-w DIR]
		                [-s ADDR] [-z SIZE] [-o DIR]
		Build the trusted OS, TF-A, the combined image and hekate.

		  -t OS      trusted OS: trusty or optee (default: $TRUSTED_OS)
		  -b BASE    TF-A tree: fork or upstream (default: $TFA_BASE)
		  -c PREFIX  AArch64 cross compiler prefix (default: $CROSS_COMPILE)
		  -a PREFIX  arm-none-eabi cross compiler prefix for hekate
		             (default: $HEKATE_CROSS_COMPILE)
		  -w DIR     Trusty source tree (default: $TRUSTY_TREE)
		  -s ADDR    OP-TEE shared memory base (default: $OPTEE_SHMEM_BASE)
		  -z SIZE    OP-TEE shared memory size (default: $OPTEE_SHMEM_SIZE)
		  -o DIR     output directory (default: $OUTPUT_DIR)
		  -h         show this help
	EOF
}

main() {
	local _opt
	while getopts ':t:b:c:a:w:s:z:o:h' _opt; do
		case $_opt in
		t) TRUSTED_OS=$OPTARG ;;
		b) TFA_BASE=$OPTARG ;;
		c) CROSS_COMPILE=$(absolute_prefix "$OPTARG") ;;
		a) HEKATE_CROSS_COMPILE=$(absolute_prefix "$OPTARG") ;;
		w) TRUSTY_TREE=$(absolute_path "$OPTARG") ;;
		s) OPTEE_SHMEM_BASE=$OPTARG ;;
		z) OPTEE_SHMEM_SIZE=$OPTARG ;;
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
	check_trusted_os "$TRUSTED_OS"
	check_tfa_base "$TFA_BASE"

	mkdir -p "$OUTPUT_DIR"

	case $TRUSTED_OS in
	trusty)
		"$PROJECT_ROOT/trusty/build.sh" -w "$TRUSTY_TREE" -o "$OUTPUT_DIR"
		;;
	optee)
		"$PROJECT_ROOT/optee/build.sh" -c "$CROSS_COMPILE" \
			-s "$OPTEE_SHMEM_BASE" -z "$OPTEE_SHMEM_SIZE" -o "$OUTPUT_DIR"
		;;
	esac
	"$PROJECT_ROOT/tf-a/build.sh" -b "$TFA_BASE" -t "$TRUSTED_OS" \
		-c "$CROSS_COMPILE" -o "$OUTPUT_DIR"
	"$PROJECT_ROOT/build/mkimage.sh" -t "$TRUSTED_OS" -o "$OUTPUT_DIR"

	"$PROJECT_ROOT/hekate/build.sh" -c "$HEKATE_CROSS_COMPILE" -o "$OUTPUT_DIR"

	echo
	echo "artifacts in $OUTPUT_DIR:"
	md5sum "$OUTPUT_DIR"/*.bin
}

main "$@"

#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Assemble the TF-A and BL32 image.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/env.sh"

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-t OS] [-a FILE] [-i FILE] [-o DIR]
		Pad bl31.bin to BL31_SIZE and append the BL32 image as bl31-OS.bin.

		  -t OS    trusted OS: trusty or optee (default: $TRUSTED_OS)
		  -a FILE  BL31 image (default: DIR/bl31.bin)
		  -i FILE  BL32 image (default: DIR/lk.bin or DIR/tee-raw.bin)
		  -o DIR   output directory (default: $OUTPUT_DIR)
		  -h       show this help
	EOF
}

default_bl32_image() {
	case $TRUSTED_OS in
	trusty) printf '%s\n' "$OUTPUT_DIR/lk.bin" ;;
	optee) printf '%s\n' "$OUTPUT_DIR/tee-raw.bin" ;;
	esac
}

validate_inputs() {
	local -r _bl31_image=$1 _bl32_image=$2
	local -r _bl31_limit=$((BL31_SIZE)) _bl32_limit=$((TZDRAM_SIZE - BL31_SIZE))
	local _bl31_size _bl32_size

	[[ -f $_bl31_image ]] || die "no BL31 image at $_bl31_image"
	[[ -f $_bl32_image ]] || die "no BL32 image at $_bl32_image"

	_bl31_size=$(stat -c %s "$_bl31_image")
	((_bl31_size <= _bl31_limit)) ||
		die "$(basename "$_bl31_image") is $_bl31_size bytes, over BL31_SIZE $_bl31_limit"

	_bl32_size=$(stat -c %s "$_bl32_image")
	((_bl32_size <= _bl32_limit)) ||
		die "$(basename "$_bl32_image") is $_bl32_size bytes, over the $_bl32_limit available for BL32"
}

# Both images start with a fixed instruction: lk with a bl, OP-TEE with mov x19, x0.
check_bl32_header() {
	local -r _bl32_image=$1
	local _first_word _expected

	_first_word=$(od -An -tx4 -N4 --endian=little "$_bl32_image" | tr -d ' ')
	case $TRUSTED_OS in
	trusty) [[ $_first_word == 94* || $_first_word == 14* ]] && return ;;
	optee) [[ $_first_word == aa0003f3 ]] && return ;;
	esac
	echo "warning: $(basename "$_bl32_image") starts with 0x$_first_word, which is not a $TRUSTED_OS entry point" >&2
}

assemble_image() {
	local -r _bl31_image=$1 _bl32_image=$2 _output_image=$3

	cp "$_bl31_image" "$_output_image"
	truncate -s "$((BL31_SIZE))" "$_output_image"
	cat "$_bl32_image" >>"$_output_image"
}

print_summary() {
	local -r _bl31_image=$1 _bl32_image=$2 _output_image=$3
	local _bl31_size _bl32_size

	_bl31_size=$(stat -c %s "$_bl31_image")
	_bl32_size=$(stat -c %s "$_bl32_image")
	echo "$_output_image  $(stat -c %s "$_output_image") bytes  (bl31 $_bl31_size + bl32 $_bl32_size)"
	md5sum "$_output_image"
}

main() {
	local _opt _bl31_image='' _bl32_image='' _output_image
	while getopts ':t:a:i:o:h' _opt; do
		case $_opt in
		t) TRUSTED_OS=$OPTARG ;;
		a) _bl31_image=$(absolute_path "$OPTARG") ;;
		i) _bl32_image=$(absolute_path "$OPTARG") ;;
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
	[[ -n $_bl31_image ]] || _bl31_image=$OUTPUT_DIR/bl31.bin
	[[ -n $_bl32_image ]] || _bl32_image=$(default_bl32_image)
	_output_image=$OUTPUT_DIR/bl31-$TRUSTED_OS.bin

	validate_inputs "$_bl31_image" "$_bl32_image"
	mkdir -p "$OUTPUT_DIR"
	assemble_image "$_bl31_image" "$_bl32_image" "$_output_image"
	check_bl32_header "$_bl32_image"
	print_summary "$_bl31_image" "$_bl32_image" "$_output_image"
}

main "$@"

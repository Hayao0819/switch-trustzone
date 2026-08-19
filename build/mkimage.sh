#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Assemble the TF-A and Trusty image.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/env.sh"

validate_inputs() {
	local -r _bl31_image=$1 _lk_image=$2
	local -r _bl31_limit=$((BL31_SIZE)) _bl32_limit=$((TZDRAM_SIZE - BL31_SIZE))
	local _bl31_size _lk_size

	[[ -f $_bl31_image ]] || die "no bl31.bin at $_bl31_image"
	[[ -f $_lk_image ]] || die "no lk.bin at $_lk_image"

	_bl31_size=$(stat -c %s "$_bl31_image")
	((_bl31_size <= _bl31_limit)) ||
		die "bl31.bin is $_bl31_size bytes, over BL31_SIZE $_bl31_limit"

	_lk_size=$(stat -c %s "$_lk_image")
	((_lk_size <= _bl32_limit)) ||
		die "lk.bin is $_lk_size bytes, over the $_bl32_limit available for BL32"
}

assemble_image() {
	local -r _bl31_image=$1 _lk_image=$2 _output_image=$3
	local -r _bl31_limit=$((BL31_SIZE))

	cp "$_bl31_image" "$_output_image"
	truncate -s "$_bl31_limit" "$_output_image"
	cat "$_lk_image" >>"$_output_image"
}

check_lk_header() {
	local -r _lk_image=$1
	local _first_word

	_first_word=$(od -An -tx4 -N4 --endian=little "$_lk_image" | tr -d ' ')
	case $_first_word in
	94* | 14*) ;;
	*) echo "warning: lk.bin starts with 0x$_first_word, which TF-A may not read as AArch64" >&2 ;;
	esac
}

print_summary() {
	local -r _bl31_image=$1 _lk_image=$2 _output_image=$3
	local _bl31_size _lk_size

	_bl31_size=$(stat -c %s "$_bl31_image")
	_lk_size=$(stat -c %s "$_lk_image")
	echo "$_output_image  $(stat -c %s "$_output_image") bytes  (bl31 $_bl31_size + bl32 $_lk_size)"
	md5sum "$_output_image"
}

main() {
	local -r _bl31_image=${1:-$OUTPUT_DIR/bl31.bin}
	local -r _lk_image=${2:-$OUTPUT_DIR/lk.bin}
	local -r _output_image=$OUTPUT_DIR/bl31-trusty.bin

	validate_inputs "$_bl31_image" "$_lk_image"
	mkdir -p "$OUTPUT_DIR"
	assemble_image "$_bl31_image" "$_lk_image" "$_output_image"
	check_lk_header "$_lk_image"
	print_summary "$_bl31_image" "$_lk_image" "$_output_image"
}

main "$@"

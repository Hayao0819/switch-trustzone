#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Demonstrate TrustZone memory isolation.

set -eEuo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR
readonly BL32_BASE=0xFF840000
readonly GREEN='\033[32m' RED='\033[31m' BOLD='\033[1m' RESET='\033[0m'
declare -rA TRUSTED_OS_UIDS=(
	['f025ee40 4c30bca2 73a14c8c f18a7dc5']=Trusty
	['384fb3e0 e7f811e3 af630002 a5d5c51b']=OP-TEE
)

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-i FILE]
		Ask the trusted OS for its UID and show which DRAM reads the memory
		controller blocks. Run as root on the device.

		  -i FILE  BL32 image to compare with TZDRAM (default: the first of
		           lk.bin and tee-raw.bin found here or in build/out)
		  -h       show this help
	EOF
}

say() {
	# shellcheck disable=SC2059
	printf "$@"
	printf '\n'
}

mc_irq_count() {
	awk '/mc_status/ { sum=0; for (i=2; i<=5; i++) sum+=$i; print sum }' /proc/interrupts
}

find_bl32_image() {
	local _candidate
	for _candidate in "$SCRIPT_DIR"/{,../build/out/}{lk.bin,tee-raw.bin}; do
		[[ -f $_candidate ]] && {
			printf '%s\n' "$_candidate"
			return
		}
	done
}

scan_boundary() {
	local _address _irq_before _irq_after _read_value
	local -a _addresses=(
		0xFF400000 0xFF5FF000 0xFF700000 0xFF7FF000
		0xFF800000 0xFF840000 0xFFFFF000
	)

	for _address in "${_addresses[@]}"; do
		_irq_before=$(mc_irq_count)
		_read_value=$(busybox devmem "$_address" 32)
		_irq_after=$(mc_irq_count)
		if [[ $_irq_after != "$_irq_before" ]]; then
			say "  %-12s %-12s ${RED}blocked${RESET}" "$_address" "$_read_value"
		else
			say "  %-12s %-12s ${GREEN}allowed${RESET}" "$_address" "$_read_value"
		fi
	done
}

cleanup() {
	rmmod tzdemo 2>/dev/null || true
}

main() {
	local _opt _bl32_image='' _kernel_log _uid_line _uid _control_address
	local _kernel_read_value _image_word _irq_before _irq_after
	while getopts ':i:h' _opt; do
		case $_opt in
		i) _bl32_image=$OPTARG ;;
		h)
			usage
			exit 0
			;;
		:)
			echo "error: option -$OPTARG needs an argument" >&2
			exit 2
			;;
		*)
			echo "error: unknown option -$OPTARG" >&2
			echo "Try '${0##*/} -h' for help." >&2
			exit 2
			;;
		esac
	done
	shift $((OPTIND - 1))
	(($# == 0)) || {
		echo "error: unexpected argument: $1" >&2
		exit 2
	}
	[[ -n $_bl32_image ]] || _bl32_image=$(find_bl32_image || true)
	[[ -z $_bl32_image || -f $_bl32_image ]] || {
		echo "error: no BL32 image at $_bl32_image" >&2
		exit 1
	}

	((EUID == 0)) || {
		echo 'error: run as root' >&2
		exit 1
	}
	trap cleanup EXIT
	cleanup
	insmod "$SCRIPT_DIR/tzdemo.ko"
	_kernel_log=$(dmesg | sed -n 's/^\[[^]]*\] tzdemo //p')
	_uid_line=$(sed -n '/TRUSTED_OS_UID/{s/^ *//;p;}' <<<"$_kernel_log" | tail -1)
	_uid=$(awk '{printf "%s %s %s %s", $(NF-3), $(NF-2), $(NF-1), $NF}' <<<"$_uid_line")
	_control_address=$(sed -n 's/^  phys=//p' <<<"$_kernel_log" | tail -1)
	_kernel_read_value=$(awk '/read BL32/ { value=$NF } END { print value }' <<<"$_kernel_log")

	say "${BOLD}TrustZone isolation — Nintendo Switch (Tegra X1)${RESET}"
	say 'kernel: %s  CPUs: %s' "$(uname -r)" "$(nproc)"
	if [[ -n ${TRUSTED_OS_UIDS[$_uid]:-} ]]; then
		say "Trusted OS UID: ${GREEN}%s${RESET} (%s)" "$_uid" "${TRUSTED_OS_UIDS[$_uid]}"
	else
		say "Trusted OS UID: ${RED}%s${RESET}" "$_uid"
	fi

	say '\nControl page at %s:' "$_control_address"
	"$SCRIPT_DIR/tzmem" "$_control_address" 64 | sed 's/^/  /'

	_irq_before=$(mc_irq_count)
	say '\nTZDRAM at %s:' "$BL32_BASE"
	"$SCRIPT_DIR/tzmem" "$BL32_BASE" 32 | sed 's/^/  /'
	_irq_after=$(mc_irq_count)
	say 'kernel read: %s' "$_kernel_read_value"
	say 'mc_status IRQs: %s -> %s' "$_irq_before" "$_irq_after"

	if [[ -n $_bl32_image ]]; then
		_image_word=$(od -An -tx4 -N4 --endian=little "$_bl32_image" | tr -d ' ')
		say '\n%s first word: 0x%s' "$(basename "$_bl32_image")" "$_image_word"
		od -A n -t x1 -N 32 "$_bl32_image" | sed 's/^ */  /'
	fi

	say '\nTZDRAM boundary:'
	scan_boundary
}

main "$@"

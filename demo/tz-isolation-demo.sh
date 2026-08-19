#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Demonstrate TrustZone memory isolation.

set -eEuo pipefail

SCRIPT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
readonly SCRIPT_DIR
readonly BL32_BASE=0xFF840000
readonly EXPECTED_IMAGE_WORD=0x94000676
readonly EXPECTED_TRUSTY_UID='f025ee40 4c30bca2 73a14c8c f18a7dc5'
readonly GREEN='\033[32m' RED='\033[31m' BOLD='\033[1m' RESET='\033[0m'

say() {
	# shellcheck disable=SC2059
	printf "$@"
	printf '\n'
}

mc_irq_count() {
	awk '/mc_status/ { sum=0; for (i=2; i<=5; i++) sum+=$i; print sum }' /proc/interrupts
}

find_lk_image() {
	local _candidate
	for _candidate in "$SCRIPT_DIR/lk.bin" "$SCRIPT_DIR/../build/out/lk.bin"; do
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
	local _kernel_log _uid_line _trusty_uid _control_address
	local _kernel_read_value _lk_image _irq_before _irq_after

	((EUID == 0)) || {
		echo 'error: run as root' >&2
		exit 1
	}
	trap cleanup EXIT
	cleanup
	insmod "$SCRIPT_DIR/tzdemo.ko"
	_kernel_log=$(dmesg | sed -n 's/^\[[^]]*\] tzdemo //p')
	_uid_line=$(sed -n '/TRUSTED_OS_UID/{s/^ *//;p;}' <<<"$_kernel_log" | tail -1)
	_trusty_uid=$(awk '{printf "%s %s %s %s", $(NF-3), $(NF-2), $(NF-1), $NF}' <<<"$_uid_line")
	_control_address=$(sed -n 's/^  phys=//p' <<<"$_kernel_log" | tail -1)
	_kernel_read_value=$(awk '/read BL32/ { value=$NF } END { print value }' <<<"$_kernel_log")

	say "${BOLD}TrustZone isolation — Nintendo Switch (Tegra X1)${RESET}"
	say 'kernel: %s  CPUs: %s' "$(uname -r)" "$(nproc)"
	if [[ $_trusty_uid == "$EXPECTED_TRUSTY_UID" ]]; then
		say "Trusty UID: ${GREEN}%s${RESET}" "$_trusty_uid"
	else
		say "Trusty UID: ${RED}%s${RESET}" "$_trusty_uid"
	fi

	say '\nControl page at %s:' "$_control_address"
	"$SCRIPT_DIR/tzmem" "$_control_address" 64 | sed 's/^/  /'

	_irq_before=$(mc_irq_count)
	say '\nTZDRAM at %s:' "$BL32_BASE"
	"$SCRIPT_DIR/tzmem" "$BL32_BASE" 32 | sed 's/^/  /'
	_irq_after=$(mc_irq_count)
	say 'kernel read: %s  expected image word: %s' "$_kernel_read_value" "$EXPECTED_IMAGE_WORD"
	say 'mc_status IRQs: %s -> %s' "$_irq_before" "$_irq_after"

	_lk_image=$(find_lk_image || true)
	if [[ -n $_lk_image ]]; then
		say '\nlk.bin prefix:'
		od -A n -t x1 -N 32 "$_lk_image" | sed 's/^ */  /'
	fi

	say '\nTZDRAM boundary:'
	scan_boundary
}

main "$@"

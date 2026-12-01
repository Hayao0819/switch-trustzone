#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build whatever is missing and boot L4T Ubuntu with BL31 and a trusted OS on the emulator.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-t OS] [-s] [-c] [-G] [-H] [-u NAME | -w] [-r] [-m PORT]
		Build QEMU, BL31 with the trusted OS, this repository's hekate, the SD card
		image and, for OP-TEE, the L4T kernel with its driver, skipping what
		exists. Then boot switchroot Ubuntu through hekate in a QEMU window.
		Firmware for the emulator logs to UART-A and goes to
		$OUTPUT_DIR/emulator-OS, apart from the hardware builds.
		Outside a Nix dev shell, the script reruns itself in nix develop.

		  -t OS    trusted OS: trusty or optee (default: $TRUSTED_OS)
		  -s       only start BL31 and the trusted OS from a stub and query it
		           over SMC, without hekate or Linux
		  -c       no window; the serial console stays on the terminal
		  -G       boot with the GPU (nvgpu) instead of Xorg on fbdev
		  -H       stop at the hekate menu instead of booting Ubuntu; without it,
		           hold Page Down (volume down) during the 3 s boot logo for the menu
		  -u NAME  user to create and log in on a new image (default: switch,
		           password the same)
		  -w       keep the first-boot setup on a new image instead of creating a user
		  -r       rebuild the firmware and the SD card image
		  -m PORT  open the QEMU monitor on 127.0.0.1:PORT
		  -h       show this help
	EOF
}

# hekate-8m reads its menu from hekate_ipl-tz.ini on the FAT partition at 1 MiB.
set_autoboot() {
	local -r _sd=$1 _autoboot=$2 _ini=::/bootloader/hekate_ipl-tz.ini
	local _line _config=''
	while IFS= read -r _line; do
		[[ $_line != autoboot=* ]] || _line=autoboot=$_autoboot
		_config+=$_line$'\n'
	done < <(MTOOLS_SKIP_CHECK=1 mtype -i "$_sd@@1M" "$_ini")
	printf '%s' "$_config" | MTOOLS_SKIP_CHECK=1 mcopy -o -i "$_sd@@1M" - "$_ini"
}

# Runs a step unless every listed output exists; -r forces it.
build_unless() {
	local _missing=$REBUILD
	while [[ $1 != -- ]]; do
		[[ -e $1 ]] || _missing=1
		shift
	done
	shift
	((_missing == 0)) || "$@"
}

build_firmware() {
	local -r _out=$1
	if [[ $TRUSTED_OS == trusty && ! -f $_out/lk.bin ]]; then
		[[ -d $TRUSTY_TREE/.repo ]] ||
			die "no Trusty tree at $TRUSTY_TREE; run trusty/sync.sh first (about 52 GiB)"
	fi
	build_unless "$_out/bl31-$TRUSTED_OS.bin" -- build_trusted_os "$_out"
	build_unless "$_out/hekate.bin" "$_out/nyx-tz.bin" -- "$PROJECT_ROOT/hekate/build.sh" -o "$_out"
}

build_trusted_os() {
	local -r _out=$1
	if [[ $TRUSTED_OS == optee ]]; then
		"$PROJECT_ROOT/optee/build.sh" -u -o "$_out"
	else
		"$PROJECT_ROOT/trusty/build.sh" -o "$_out"
	fi
	"$PROJECT_ROOT/tf-a/build.sh" -u -t "$TRUSTED_OS" -o "$_out"
	"$PROJECT_ROOT/build/mkimage.sh" -t "$TRUSTED_OS" -o "$_out"
}

main() {
	if [[ -z ${IN_NIX_SHELL:-} ]]; then
		command -v nix >/dev/null || die "run this inside nix develop, or install Nix"
		exec nix develop "$PROJECT_ROOT" --command "${BASH_SOURCE[0]}" "$@"
	fi
	local _opt _stub=0 _display=gtk _gpu=0 _monitor='' _menu=0 _user=switch _out _qemu _sd
	local -a _mksd_args=() _run_args=()
	REBUILD=0
	while getopts ':t:scGHu:wrm:h' _opt; do
		case $_opt in
		t) TRUSTED_OS=$OPTARG ;;
		s) _stub=1 ;;
		c) _display=none ;;
		G) _gpu=1 ;;
		H) _menu=1 ;;
		u) _user=$OPTARG ;;
		w) _user='' ;;
		r) REBUILD=1 ;;
		m) _monitor=$OPTARG ;;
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
	_out=$OUTPUT_DIR/emulator-$TRUSTED_OS
	_qemu=$OUTPUT_DIR/qemu-system-aarch64
	[[ -z $_monitor ]] || _run_args+=(-m "$_monitor")

	[[ -x $_qemu ]] || "$PROJECT_ROOT/emulator/build.sh"
	build_firmware "$_out"
	if ((_stub)); then
		exec "$PROJECT_ROOT/emulator/run.sh" -t "$TRUSTED_OS" -q "$_qemu" -o "$_out" "${_run_args[@]}"
	fi

	[[ -d $HEKATE_RELEASE_DIR && -d $NOBLE_RELEASE_DIR ]] || "$PROJECT_ROOT/emulator/fetch.sh"
	if [[ $TRUSTED_OS == optee ]]; then
		# Only the rebuilt kernel has the OP-TEE driver.
		build_unless "$_out/uImage" "$_out/linux-modules.tar.gz" -- "$PROJECT_ROOT/optee/linux/build.sh" -o "$_out"
		_mksd_args+=(-l)
	fi
	[[ -z $_user ]] || _mksd_args+=(-u "$_user")
	_sd=$_out/sd-gpu.img
	if ((_gpu == 0)); then
		_sd=$_out/sd.img
		_mksd_args+=(-g)
	fi
	build_unless "$_sd" -- "$PROJECT_ROOT/emulator/mksd.sh" -t "$TRUSTED_OS" -b "$_out" "${_mksd_args[@]}" -o "$_sd"
	set_autoboot "$_sd" $((!_menu))

	exec "$PROJECT_ROOT/emulator/run.sh" -d "$_sd" -q "$_qemu" -o "$_out" -D "$_display" "${_run_args[@]}"
}

main "$@"

#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Boot BL31 and its BL32 on the emulated Tegra X1, directly or through hekate.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

readonly STUB_BASE=0x80000000 BL33_BASE=0xaa000000

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-M MACHINE] [-t OS] [-i FILE] [-d FILE [-k FILE]] [-q FILE] [-c PREFIX] [-D DISPLAY] [-m PORT] [-s SECONDS] [-o DIR]
		Load bl31-OS.bin into TZDRAM, start CPU0 at EL3 through a stub that hands
		BL31 its parameters like hekate does, and print UART-A. BL33 queries the
		trusted OS over SMC (emulator/smcprobe.S) and prints the replies.
		With -d, boot hekate on the BPMP from the SD image instead
		(see emulator/mksd.sh); this needs tegrax1plus.

		  -M MACHINE  tegrax1 (Erista) or tegrax1plus (Mariko)
		              (default: tegrax1plus with -d, tegrax1 without)
		  -t OS       trusted OS: trusty or optee (default: $TRUSTED_OS)
		  -i FILE     combined image (default: DIR/bl31-OS.bin)
		  -d FILE     SD card image to boot through hekate
		  -k FILE     hekate payload for -d
		              (default: $HEKATE_RELEASE_DIR/hekate_ctcaer_$HEKATE_RELEASE.bin)
		  -q FILE     QEMU binary (default: DIR/qemu-system-aarch64)
		  -c PREFIX   AArch64 cross compiler prefix for the stub (default: $CROSS_COMPILE)
		  -D DISPLAY  QEMU display: none, gtk or sdl (default: none)
		  -m PORT     QEMU monitor on 127.0.0.1:PORT (default: no monitor)
		  -s SECONDS  stop QEMU after this long, 0 to keep it running (default: 0)
		  -o DIR      build output directory (default: $OUTPUT_DIR)
		  -h          show this help
	EOF
}

build_stub() {
	local -r _work_dir=$1
	"${CROSS_COMPILE}gcc" -nostdlib -static -no-pie -Wl,-Ttext="$STUB_BASE" -Wl,--build-id=none \
		-o "$_work_dir/boot.elf" "$PROJECT_ROOT/emulator/boot.S"
	"${CROSS_COMPILE}objcopy" -O binary -j .text "$_work_dir/boot.elf" "$_work_dir/boot.bin"
	"${CROSS_COMPILE}gcc" -nostdlib -static -no-pie -Wl,-Ttext="$BL33_BASE" -Wl,--build-id=none \
		-o "$_work_dir/smcprobe.elf" "$PROJECT_ROOT/emulator/smcprobe.S"
	"${CROSS_COMPILE}objcopy" -O binary -j .text "$_work_dir/smcprobe.elf" "$_work_dir/bl33.bin"
}

write_fuses() {
	local -r _fuses=$1
	# Offsets are from fuse 0x98; the file ends at 0x400. SKU_INFO 0x83 (ODIN) and
	# RESERVED_ODM4 0x10040 (Iowa, DRAM ID 8) are what hekate's Minerva needs.
	rm -f "$_fuses"
	truncate -s $((0x368)) "$_fuses"
	printf '\x83\x00\x00\x00' | dd of="$_fuses" bs=1 seek=$((0x110 - 0x98)) conv=notrunc status=none
	printf '\x40\x00\x01\x00' | dd of="$_fuses" bs=1 seek=$((0x1d8 - 0x98)) conv=notrunc status=none
}

run_hekate() {
	local -r _machine=$1 _qemu=$2 _hekate=$3 _sd=$4 _work_dir=$5
	shift 5

	write_fuses "$_work_dir/fuses.bin"
	# The loader that starts hekate on Mariko leaves "T214" and "MDC0" in SECURE_SCRATCH108/109.
	"$@" "$_qemu" -machine "$_machine" -m 4G "${QEMU_UI[@]}" \
		-serial stdio \
		-object "secret,id=tegra.fuse.cache,file=$_work_dir/fuses.bin,format=raw" \
		-global driver=tegra.pmc,property=cold-reset-regs,value=0xB08:0x34313254 \
		-global driver=tegra.pmc,property=cold-reset-regs,value=0xB0C:0x3043444d \
		-bootloader "$_hekate" \
		-drive "if=sd,index=0,format=raw,file=$_sd" ||
		[[ $? == 124 ]]
}

main() {
	local _opt _machine='' _image='' _qemu='' _seconds=0 _work_dir _hekate='' _sd=''
	local _display=none _monitor=''
	local -a _timeout=()
	while getopts ':M:t:i:k:d:q:c:D:m:s:o:h' _opt; do
		case $_opt in
		M) _machine=$OPTARG ;;
		t) TRUSTED_OS=$OPTARG ;;
		i) _image=$(absolute_path "$OPTARG") ;;
		k) _hekate=$(absolute_path "$OPTARG") ;;
		d) _sd=$(absolute_path "$OPTARG") ;;
		q) _qemu=$(absolute_path "$OPTARG") ;;
		c) CROSS_COMPILE=$(absolute_prefix "$OPTARG") ;;
		D) _display=$OPTARG ;;
		m) _monitor=$OPTARG ;;
		s) _seconds=$OPTARG ;;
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
	[[ $_seconds =~ ^[0-9]+$ ]] || usage_error "-s needs a number of seconds: $_seconds"
	case $_display in
	none | gtk | sdl) ;;
	*) usage_error "unknown display: $_display" ;;
	esac
	[[ -z $_monitor || $_monitor =~ ^[0-9]+$ ]] || usage_error "-m needs a port number: $_monitor"
	# The panel is mounted portrait in a landscape case.
	QEMU_UI=(-display "$_display" -global "driver=tegra.dc,property=rotate,value=90")
	if [[ -n $_monitor ]]; then
		QEMU_UI+=(-monitor "tcp:127.0.0.1:$_monitor,server,nowait")
	else
		QEMU_UI+=(-monitor none)
	fi
	[[ -n $_sd || -z $_hekate ]] || usage_error "-k needs -d"
	if [[ -n $_sd ]]; then
		[[ -n $_hekate ]] || _hekate=$HEKATE_RELEASE_DIR/hekate_ctcaer_$HEKATE_RELEASE.bin
		[[ -n $_machine ]] || _machine=tegrax1plus
		[[ $_machine == tegrax1plus ]] || usage_error "-d needs -M tegrax1plus"
	fi
	[[ -n $_machine ]] || _machine=tegrax1
	case $_machine in
	tegrax1 | tegrax1plus) ;;
	*) usage_error "unknown machine: $_machine" ;;
	esac
	[[ -n $_image ]] || _image=$OUTPUT_DIR/bl31-$TRUSTED_OS.bin
	[[ -n $_qemu ]] || _qemu=$OUTPUT_DIR/qemu-system-aarch64
	[[ -x $_qemu ]] || die "no QEMU at $_qemu (run emulator/build.sh)"
	((_seconds == 0)) || _timeout=(timeout --foreground "$_seconds")

	_work_dir=$OUTPUT_DIR/emulator
	mkdir -p "$_work_dir"

	if [[ -n $_hekate ]]; then
		[[ -f $_hekate ]] || die "no hekate payload at $_hekate (run emulator/fetch.sh)"
		[[ -f $_sd ]] || die "no SD image at $_sd (run emulator/mksd.sh)"
		run_hekate "$_machine" "$_qemu" "$_hekate" "$_sd" "$_work_dir" "${_timeout[@]}"
		return
	fi

	[[ -f $_image ]] || die "no image at $_image"
	build_stub "$_work_dir"

	"${_timeout[@]}" "$_qemu" -machine "$_machine" -m 4G "${QEMU_UI[@]}" \
		-serial stdio \
		-global "driver=tegra.evp,property=cpu-reset-vector,value=$STUB_BASE" \
		-device "loader,file=$_work_dir/boot.bin,addr=$STUB_BASE,force-raw=on" \
		-device "loader,file=$_image,addr=$TZDRAM_BASE,force-raw=on" \
		-device "loader,file=$_work_dir/bl33.bin,addr=$BL33_BASE,force-raw=on" ||
		[[ $? == 124 ]]
}

main "$@"

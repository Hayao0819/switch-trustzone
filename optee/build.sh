#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build OP-TEE OS and its device tree overlay.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

UART_CONSOLE=n

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-c PREFIX] [-s ADDR] [-z SIZE] [-u] [-o DIR]
		Build tee-raw.bin and optee.dtbo for the tegra210 platform.

		  -c PREFIX  cross compiler prefix (default: $CROSS_COMPILE)
		  -s ADDR    non-secure shared memory base (default: $OPTEE_SHMEM_BASE)
		  -z SIZE    non-secure shared memory size (default: $OPTEE_SHMEM_SIZE)
		  -u         log to UART-A, for the emulator
		  -o DIR     output directory (default: $OUTPUT_DIR)
		  -h         show this help
	EOF
}

parse_args() {
	local _opt
	while getopts ':c:s:z:uo:h' _opt; do
		case $_opt in
		c) CROSS_COMPILE=$(absolute_prefix "$OPTARG") ;;
		s) OPTEE_SHMEM_BASE=$OPTARG ;;
		z) OPTEE_SHMEM_SIZE=$OPTARG ;;
		u) UART_CONSOLE=y ;;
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
	[[ $OPTEE_SHMEM_BASE =~ ^0x[0-9A-Fa-f]+$ ]] || usage_error "-s needs a hex address: $OPTEE_SHMEM_BASE"
	[[ $OPTEE_SHMEM_SIZE =~ ^0x[0-9A-Fa-f]+$ ]] || usage_error "-z needs a hex size: $OPTEE_SHMEM_SIZE"
}

write_overlay() {
	cat <<-EOF
		/dts-v1/;
		/plugin/;

		/ {
			fragment@0 {
				target-path = "/";
				__overlay__ {
					firmware {
						optee {
							compatible = "linaro,optee-tz";
							method = "smc";
						};
					};

					reserved-memory {
						#address-cells = <2>;
						#size-cells = <2>;
						ranges;

						optee-shm@$(printf '%x' $((OPTEE_SHMEM_BASE))) {
							reg = <0x0 $OPTEE_SHMEM_BASE 0x0 $OPTEE_SHMEM_SIZE>;
							no-map;
						};
					};
				};
			};
		};
	EOF
}

main() {
	local -r _optee_out=$PROJECT_ROOT/optee/out

	parse_args "$@"
	ensure_patches optee
	cd "$PROJECT_ROOT/optee/upstream"
	rm -rf "$_optee_out"

	make PLATFORM=tegra210 O="$_optee_out" \
		CROSS_COMPILE="$CROSS_COMPILE" CROSS_COMPILE64="$CROSS_COMPILE" \
		CFG_TZDRAM_START="$(printf '0x%x' $((TZDRAM_BASE + BL31_SIZE)))" \
		CFG_TZDRAM_SIZE="$(printf '0x%x' $((TZDRAM_SIZE - BL31_SIZE)))" \
		CFG_SHMEM_START="$OPTEE_SHMEM_BASE" CFG_SHMEM_SIZE="$OPTEE_SHMEM_SIZE" \
		CFG_8250_UART="$UART_CONSOLE" \
		-j"$(nproc)"

	mkdir -p "$OUTPUT_DIR"
	cp "$_optee_out/core/tee-raw.bin" "$OUTPUT_DIR/tee-raw.bin"
	echo "$OUTPUT_DIR/tee-raw.bin  $(stat -c %s "$OUTPUT_DIR/tee-raw.bin") bytes"

	write_overlay >"$_optee_out/optee.dts"
	dtc -q -I dts -O dtb -o "$OUTPUT_DIR/optee.dtbo" "$_optee_out/optee.dts"
	echo "$OUTPUT_DIR/optee.dtbo"
}

main "$@"

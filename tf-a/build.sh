#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build TF-A BL31.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

SKIP_CONSOLE=1

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-b BASE] [-t OS] [-c PREFIX] [-u] [-o DIR]
		Build TF-A BL31 with the dispatcher for the chosen trusted OS.

		  -b BASE    TF-A tree: fork or upstream (default: $TFA_BASE)
		  -t OS      trusted OS: trusty or optee (default: $TRUSTED_OS)
		  -c PREFIX  cross compiler prefix, empty for a native build
		             (default: $CROSS_COMPILE)
		  -u         log to UART-A, for the emulator
		  -o DIR     output directory (default: $OUTPUT_DIR)
		  -h         show this help
	EOF
}

parse_args() {
	local _opt
	while getopts ':b:t:c:uo:h' _opt; do
		case $_opt in
		b) TFA_BASE=$OPTARG ;;
		t) TRUSTED_OS=$OPTARG ;;
		c) CROSS_COMPILE=$(absolute_prefix "$OPTARG") ;;
		u) SKIP_CONSOLE=0 ;;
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
	check_tfa_base "$TFA_BASE"
	check_trusted_os "$TRUSTED_OS"
}

main() {
	local _build_string
	local -a _toolchain_args _spd_args

	parse_args "$@"
	ensure_patches -b "$TFA_BASE" tf-a
	# Upstream identifies the toolchain by grepping `gcc -v`, which is localized.
	export LC_ALL=C
	cd "$PROJECT_ROOT/tf-a/$TFA_BASE"

	# Upstream also supports native builds through the standard tool parameters.
	if [[ $TFA_BASE == upstream ]]; then
		_toolchain_args=(
			CC="${CROSS_COMPILE}gcc"
			CPP="${CROSS_COMPILE}gcc"
			AS="${CROSS_COMPILE}gcc"
			LD="${CROSS_COMPILE}gcc"
			OC="${CROSS_COMPILE}objcopy"
			OD="${CROSS_COMPILE}objdump"
			AR="${CROSS_COMPILE}gcc-ar"
			DTC=dtc
		)
	else
		_toolchain_args=(CROSS_COMPILE="$CROSS_COMPILE")
	fi

	case $TRUSTED_OS in
	trusty) _spd_args=(SPD=trusty TRUSTY_SPD_WITH_GENERIC_SERVICES=1) ;;
	optee) _spd_args=(SPD=opteed) ;;
	esac

	make PLAT=tegra TARGET_SOC=t210 "${_toolchain_args[@]}" distclean >/dev/null

	# git am stamps fresh commit hashes on every run, and TF-A embeds git describe
	# output, so name the recorded pin to keep the binary reproducible.
	_build_string=$(submodule_pin "tf-a/$TFA_BASE")

	make PLAT=tegra TARGET_SOC=t210 "${_toolchain_args[@]}" \
		RESET_TO_BL31=1 BUILD_STRING="${_build_string:0:8}" \
		TZDRAM_BASE="$TZDRAM_BASE" TZDRAM_SIZE="$TZDRAM_SIZE" \
		"${_spd_args[@]}" \
		TEGRA_BL32_APPENDED=1 TEGRA_SKIP_CONSOLE="$SKIP_CONSOLE" \
		bl31 -j"$(nproc)"

	mkdir -p "$OUTPUT_DIR"
	cp build/tegra/t210/release/bl31.bin "$OUTPUT_DIR/bl31.bin"
	echo "$OUTPUT_DIR/bl31.bin  $(stat -c %s "$OUTPUT_DIR/bl31.bin") bytes"
}

main "$@"

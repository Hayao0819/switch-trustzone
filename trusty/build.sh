#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Build Trusty.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-w DIR] [-o DIR]
		Build lk.bin from a Trusty tree synced by trusty/sync.sh.

		  -w DIR  Trusty source tree (default: $TRUSTY_TREE)
		  -o DIR  output directory (default: $OUTPUT_DIR)
		  -h      show this help
	EOF
}

parse_args() {
	local _opt
	while getopts ':w:o:h' _opt; do
		case $_opt in
		w) TRUSTY_TREE=$(absolute_path "$OPTARG") ;;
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
	local _project_dir

	parse_args "$@"
	[[ -d $TRUSTY_TREE/.repo ]] || die "no Trusty tree at $TRUSTY_TREE (run trusty/sync.sh)"
	_project_dir=$TRUSTY_TREE/trusty/device/arm/generic-arm64/project
	[[ -d $_project_dir ]] || die "$_project_dir missing; the sync did not complete"
	cp "$PROJECT_ROOT/trusty/switch-tz-nano.mk" "$_project_dir/"

	# build.py needs 3.11 for StrEnum, and a pyenv shim can shadow a newer one.
	if ! python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))'; then
		die "python3 is $(python3 -V), need 3.11 or newer"
	fi

	cd "$TRUSTY_TREE"
	# envsetup.sh reads unset variables, so it cannot run under `set -u`.
	set +u
	# shellcheck disable=SC1091
	source trusty/vendor/google/aosp/scripts/envsetup.sh
	set -u

	# build.py only accepts projects on its own allowlist; switch-tz-nano is not.
	BUILDROOT=$TRUSTY_TREE/build-root BUILDID=switch-nano \
		"$BUILDTOOLS_BINDIR/make" switch-tz-nano -f "$LKROOT/makefile" -j"$(nproc)"

	mkdir -p "$OUTPUT_DIR"
	cp build-root/build-switch-tz-nano/lk.bin "$OUTPUT_DIR/lk.bin"
	echo "$OUTPUT_DIR/lk.bin  $(stat -c %s "$OUTPUT_DIR/lk.bin") bytes"
}

main "$@"

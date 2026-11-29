#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Sync the Trusty source tree.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

readonly TRUSTY_MANIFEST_URL=https://android.googlesource.com/trusty/manifest

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-l] [-w DIR]
		Sync the Trusty sources with the Android repo launcher.

		  -l      follow the latest upstream branch instead of the pinned revisions
		  -w DIR  Trusty source tree (default: $TRUSTY_TREE)
		  -h      show this help
	EOF
}

main() {
	local _opt _use_pinned_manifest=1
	while getopts ':lw:h' _opt; do
		case $_opt in
		l) _use_pinned_manifest=0 ;;
		w) TRUSTY_TREE=$(absolute_path "$OPTARG") ;;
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

	command -v repo >/dev/null || die "the repo launcher is not on PATH"
	python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' ||
		die "python3 is $(python3 -V), Trusty's build.py needs 3.11 or newer"

	mkdir -p "$TRUSTY_TREE"
	cd "$TRUSTY_TREE"

	repo init -u "$TRUSTY_MANIFEST_URL" -b main --depth=1 --no-use-superproject

	if ((_use_pinned_manifest)); then
		cp "$PROJECT_ROOT/trusty/switch-tz.xml" .repo/manifests/
		repo init -m switch-tz.xml
	fi

	repo sync -c --no-tags --no-use-superproject -j"$(nproc)"

	echo
	echo "synced to $TRUSTY_TREE"
	repo manifest | awk '/revision="[0-9a-f]{40}"/ { count++ } END { print "projects pinned:", count + 0 }'
}

main "$@"

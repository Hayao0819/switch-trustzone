#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Assemble the emulator tree: merge the Tegra fork into upstream QEMU.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

readonly TREE=$PROJECT_ROOT/emulator/upstream

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-c]
		Check out emulator/upstream at its pin, merge emulator/fork into it with
		upstream winning every conflict, and apply emulator/patches on top.

		  -c  only check; exit 0 if applied, 1 if at the pin, 2 otherwise
		  -h  show this help
	EOF
}

merge_fork() {
	local -r _fork_pin=$1
	local _path _upstream_link

	git -C "$TREE" fetch -q "$PROJECT_ROOT/emulator/fork" "$_fork_pin"
	# Conflicts are checked below; the merge itself reports every submodule.
	git -C "$TREE" merge -q --no-ff --no-commit -X ours "$_fork_pin" >/dev/null 2>&1 || true
	# The fork's submodule bumps are not part of the Tegra support.
	while read -r _path; do
		_upstream_link=$(git -C "$TREE" rev-parse -q --verify "HEAD:$_path") || continue
		git -C "$TREE" update-index --cacheinfo "160000,$_upstream_link,$_path"
	done < <(git -C "$TREE" ls-files -s | awk '$1 == 160000 { print $4 }' | sort -u)
	if git -C "$TREE" ls-files -u | grep -q .; then
		git -C "$TREE" ls-files -u >&2
		die "emulator: the merge left conflicts outside the submodules"
	fi
	git -C "$TREE" commit -q -m "Merge tegra_qemu ${_fork_pin:0:12} into QEMU"
}

main() {
	local _opt _check_only=0 _pin _fork_pin _patch
	local -a _patches
	while getopts ':ch' _opt; do
		case $_opt in
		c) _check_only=1 ;;
		h)
			usage
			exit 0
			;;
		*) usage_error "unknown option -$OPTARG" ;;
		esac
	done
	shift $((OPTIND - 1))
	(($# == 0)) || usage_error "unexpected argument: $1"

	_pin=$(submodule_pin emulator/upstream)
	_fork_pin=$(submodule_pin emulator/fork)
	mapfile -t _patches < <(patch_series "$PROJECT_ROOT/emulator/patches")
	if ((_check_only)); then
		series_status "$TREE" "$_pin" "${_patches[@]}"
		return
	fi

	[[ -e $TREE/.git ]] || die "emulator/upstream is not checked out (git submodule update --init)"
	[[ -e $PROJECT_ROOT/emulator/fork/.git ]] || die "emulator/fork is not checked out (git submodule update --init)"
	git -C "$TREE" checkout -q -B switch-tz "$_pin"
	merge_fork "$_fork_pin"
	for _patch in "${_patches[@]}"; do
		git -C "$TREE" am -q "$_patch" ||
			die "emulator: $(basename "$_patch") failed to apply"
	done
	echo "emulator: tegra_qemu ${_fork_pin:0:12} merged onto ${_pin:0:12}, ${#_patches[@]} patches"
}

main "$@"

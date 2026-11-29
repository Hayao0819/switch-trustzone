#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Assemble a patched TF-A tree.

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

# Upstream only: rewinds plat/nvidia/tegra before the fork is replayed on top.
readonly REWIND_SERIES=00-rewind-upstream

apply_series() {
	local -r _tree=$1
	shift
	local _patch
	for _patch; do
		git -C "$_tree" am -q "$_patch" ||
			die "tf-a: $(basename "$_patch") failed to apply"
	done
}

replay_fork() {
	local -r _tree=$1 _upstream_pin=$2
	local -r _skip_subject='xlat_tables_v2: fix building with max logging'
	local _fork_pin _merge_base _commit _subject

	apply_series "$_tree" "$PROJECT_ROOT"/tf-a/patches/"$REWIND_SERIES"/*.patch
	_fork_pin=$(submodule_pin tf-a/fork)
	git -C "$_tree" fetch -q "$PROJECT_ROOT/tf-a/fork" switch-v5-atf2.6
	_merge_base=$(git -C "$_tree" merge-base "$_upstream_pin" "$_fork_pin")
	while IFS= read -r _commit; do
		_subject=$(git -C "$_tree" log -1 --format=%s "$_commit")
		[[ $_subject == *"$_skip_subject"* ]] && continue
		git -C "$_tree" cherry-pick -x "$_commit" || {
			echo "Conflict on: $_subject" >&2
			echo "Resolve, then run: git -C $_tree cherry-pick --continue" >&2
			exit 1
		}
	done < <(git -C "$_tree" rev-list --reverse "$_merge_base..$_fork_pin")
}

usage() {
	cat <<-EOF
		Usage: ${0##*/} [-b BASE] [-c]
		Check out a TF-A submodule pin and apply this project's patches.

		  -b BASE  fork or upstream (default: $TFA_BASE)
		  -c       only check; exit 0 if applied, 1 if at the pin, 2 otherwise
		  -h       show this help
	EOF
}

# Prints the patches that end up on top of the tree, in order.
top_series() {
	patch_series "$PROJECT_ROOT/tf-a/patches" "$1" | grep -v "/$REWIND_SERIES/" || true
}

main() {
	local _opt _check_only=0 _tree _pin
	local -a _series
	while getopts ':b:ch' _opt; do
		case $_opt in
		b) TFA_BASE=$OPTARG ;;
		c) _check_only=1 ;;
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

	_tree=$PROJECT_ROOT/tf-a/$TFA_BASE
	_pin=$(submodule_pin "tf-a/$TFA_BASE")
	mapfile -t _series < <(top_series "$TFA_BASE")
	if ((_check_only)); then
		series_status "$_tree" "$_pin" "${_series[@]}"
		return
	fi

	[[ -e $_tree/.git ]] || die "tf-a/$TFA_BASE is not checked out (git submodule update --init)"
	git -C "$_tree" checkout -q -B switch-tz "$_pin"
	if [[ $TFA_BASE == upstream ]]; then
		replay_fork "$_tree" "$_pin"
	fi
	apply_series "$_tree" "${_series[@]}"

	echo "tf-a: $TFA_BASE, $(git -C "$_tree" rev-list --count "$_pin"..HEAD) commits onto ${_pin:0:12}"
}

main "$@"

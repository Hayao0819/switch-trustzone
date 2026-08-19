#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
#
# Assemble a patched TF-A tree.
# Usage: assemble.sh [fork|upstream]

set -eEuo pipefail

# shellcheck source=build/env.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/../build/env.sh"

submodule_pin() {
	local -r _submodule_path=$1
	local _pin
	_pin=$(git -C "$PROJECT_ROOT" ls-files -s "$_submodule_path" | awk '{print $2}')
	[[ -n $_pin ]] || die "$_submodule_path is not registered as a submodule"
	printf '%s\n' "$_pin"
}

apply_series() {
	local -r _tree=$1 _patch_dir=$2
	local _patch
	for _patch in "$_patch_dir"/*.patch; do
		git -C "$_tree" am -q "$_patch" ||
			die "tf-a: $(basename "$_patch") failed to apply"
	done
}

replay_fork() {
	local -r _tree=$1 _upstream_pin=$2
	local -r _skip_subject='xlat_tables_v2: fix building with max logging'
	local _fork_pin _merge_base _commit _subject

	apply_series "$_tree" "$PROJECT_ROOT/tf-a/pre-patches"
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

apply_project_patches() {
	local -r _tree=$1 _base_name=$2
	local _patch
	for _patch in "$PROJECT_ROOT"/tf-a/patches/*.patch; do
		if [[ $_base_name == upstream && $(basename "$_patch") == 0001-build-tolerate-RWX* ]]; then
			continue
		fi
		git -C "$_tree" am -q "$_patch" ||
			die "tf-a: $(basename "$_patch") failed to apply"
	done
}

main() {
	local -r _base_name=${1:-$TFA_BASE}
	local -r _tree=$PROJECT_ROOT/tf-a/$_base_name
	local _pin

	[[ $_base_name == fork || $_base_name == upstream ]] || die "unknown TF-A base: $_base_name"
	[[ -e $_tree/.git ]] || die "tf-a/$_base_name is not checked out (git submodule update --init)"
	_pin=$(submodule_pin "tf-a/$_base_name")
	git -C "$_tree" checkout -q -B switch-tz "$_pin"

	if [[ $_base_name == upstream ]]; then
		replay_fork "$_tree" "$_pin"
	fi
	apply_project_patches "$_tree" "$_base_name"
	if [[ $_base_name == upstream ]]; then
		apply_series "$_tree" "$PROJECT_ROOT/tf-a/upstream-fixes"
	fi

	echo "tf-a: $_base_name, $(git -C "$_tree" rev-list --count "$_pin"..HEAD) commits onto ${_pin:0:12}"
}

main "$@"
